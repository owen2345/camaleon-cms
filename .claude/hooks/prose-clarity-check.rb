#!/usr/bin/env ruby
# frozen_string_literal: true

# The Stop hook of Claude Code for the clarity check of docs/ai/prose.md. Claude Code runs it when Claude
# wants to end a turn, and gives it a JSON object on the standard input.
#
# The script lists the Markdown files that the branch changes. These are the files that changed since the branch
# left the default branch of origin, and the files that git does not track. When that list is empty, the script
# lets the turn end. Otherwise, when the list or the content changed since the last run of the session on that
# branch, the script prints a "block" decision. Claude Code then keeps the turn open, and gives the reason to
# Claude. The script asks each session one time for each change: it keeps the last state of each session and
# branch in the git folder. It keeps one turn open a maximum of three times in a row.
#
# After an error the script prints nothing and exits with 0, so it never keeps a turn open by mistake. It uses
# only the syntax of Ruby 2.6, the system Ruby of macOS, because a hook does not always get the Ruby of the project.
# No check enforces that syntax (intended): RuboCop uses the `TargetRubyVersion` of `.rubocop.yml`, and the spec
# runs the script with the Ruby of the project. On macOS, after a change, run `/usr/bin/ruby -c` on the script.

require 'digest'
require 'json'
require 'open3'

module ProseClarityCheck
  STATE_FILE = 'claude-prose-clarity.json'
  # The key of the time of the last write of a session, in seconds, next to its branches. No branch name has a
  # colon, so a key with a colon is never a branch.
  TIME = ':time'
  # The key of the number of asks in a row, since the last stop that the script let end.
  ASKS = ':asks'
  # The largest number of asks in a row. Another session or a tool can change the Markdown before each stop.
  # Without a limit, the script then keeps the turn open again and again.
  MAX_ASKS = 3
  # A run removes the state of each other session when the last write of that state is more than 14 days old.
  MAX_AGE = 14 * 24 * 60 * 60
  # A run with no change writes the state again when the last write is one day old. So the state of a session
  # that runs stays.
  REFRESH_AGE = 24 * 60 * 60
  # The largest number of file names in the reason.
  NAMED_FILES = 10
  REASON = <<~TEXT.tr("\n", ' ').strip
    Markdown files of this branch changed: %<files>s.
    A pass of the Markdown gate is no clarity check.
    Before you end the turn, do the clarity check of docs/ai/prose.md ("The clarity check").
    Read each sentence that you added or changed alone.
    Ask what the sentence tells a developer who reads the code for the first time.
    Use the plain name of each thing, or define your own term one time.
    Count again each number that the text states.
    If you changed none of these files in this turn, end the turn again.
  TEXT

  module_function

  # The output of a git command in the repository, or nil when git fails. The script reads it as UTF-8, also when
  # the locale of the hook is another one, such as the US-ASCII of a hook with no locale. A caller uses chomp on
  # it, and not strip, because strip fails on a text that is not valid UTF-8.
  def git(root, *args)
    out, status = Open3.capture2('git', '--no-optional-locks', '-C', root, *args, err: File::NULL)
    out.force_encoding(Encoding::UTF_8) if status.success?
  rescue SystemCallError
    nil
  end

  # The commit where the branch left the default branch of origin, or HEAD when origin has no such branch.
  def base(root)
    default = git(root, 'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD')
    [default&.chomp, 'origin/master', 'origin/main'].compact.each do |branch|
      commit = git(root, 'merge-base', 'HEAD', branch)
      return commit.chomp if commit
    end
    'HEAD'
  end

  # The Markdown files that the branch changes, or nil when git fails. An empty list would remove the record
  # of the branch, and the next run would ask again.
  def changed_files(root)
    changed = git(root, 'diff', '--name-only', '-z', base(root), '--', '*.md')
    untracked = git(root, 'ls-files', '--others', '--exclude-standard', '-z', '--', '*.md')
    return unless changed && untracked

    # The script splits the bytes, because split fails on a name that is not valid UTF-8.
    (changed.b.split("\0") + untracked.b.split("\0")).uniq.sort.map { |file| file.force_encoding(Encoding::UTF_8) }
  end

  # One checksum of the names and the content of the files.
  def fingerprint(root, files)
    entries = files.map do |file|
      path = File.join(root, file)
      "#{file}\0#{File.file?(path) ? Digest::SHA256.file(path).hexdigest : 'deleted'}"
    end
    Digest::SHA256.hexdigest(entries.join("\n"))
  end

  def state_path(root)
    path = git(root, 'rev-parse', '--git-path', STATE_FILE)
    File.expand_path(path.chomp, root) if path
  end

  def read_state(path)
    state = JSON.parse(File.read(path))
    state.is_a?(Hash) ? state : {}
  rescue SystemCallError, JSON::ParserError
    {}
  end

  # The names for the reason. Git and a Linux file system allow a name that is not valid UTF-8, and the JSON of the
  # reason cannot hold such a name. So the script replaces each byte that is not valid UTF-8.
  def named(files)
    rest = files.size - NAMED_FILES
    names = files.first(NAMED_FILES).map(&:scrub).join(', ')
    rest > 0 ? "#{names} and #{rest} more" : names
  end

  # The state of each session that wrote its state in the last MAX_AGE seconds. The script removes a state in an
  # earlier form.
  def recent(state, now)
    state.select do |_, entry|
      entry.is_a?(Hash) && entry[TIME].is_a?(Integer) && now - entry[TIME] <= MAX_AGE
    end
  end

  # The decision for the input of the hook: a Hash to print, or nil to let the turn end. start is a folder of
  # the repository, and now is the time in seconds.
  def decision(input, start, now = Time.now.to_i)
    root = git(start, 'rev-parse', '--show-toplevel')
    root &&= root.chomp
    path = root && state_path(root)
    return unless path

    # The JSON of the state cannot hold a branch name that is not valid UTF-8.
    branch = git(root, 'rev-parse', '--abbrev-ref', 'HEAD').to_s.chomp.scrub
    files = changed_files(root)
    return unless files

    mark = files.empty? ? nil : fingerprint(root, files)
    ask = locked(path) { record(path, input, branch, mark, now) }
    return unless ask

    { 'decision' => 'block', 'reason' => format(REASON, files: named(files)) }
  end

  # Runs the block while the script holds the lock of the state file. Without the lock, two sessions that stop
  # at one time write the state from the same old copy. Then the record of one session is lost.
  def locked(path)
    File.open("#{path}.lock", File::RDWR | File::CREAT, 0o644) do |lock|
      lock.flock(File::LOCK_EX)
      yield
    end
  end

  # Records the mark of the branch for the session of the input. Returns true when the script must ask.
  def record(path, input, branch, mark, now)
    state = read_state(path)
    # Each session has its own state. So the check stays with the session that changed the Markdown, also when
    # another session sees the change first.
    session = input['session_id'].to_s
    old = state[session].is_a?(Hash) ? state[session] : {}
    # The script ignores each key with a colon, also a key of an earlier form, and the next write removes it.
    own = old.reject { |key, _| key.start_with?(':') }
    # The script asks also in a turn that a Stop hook kept open, its own hook too. A hook of a goal can keep the
    # same stop open, and then the turn can change the Markdown after the check.
    changed = !mark.nil? && own[branch] != mark
    # stop_hook_active is true in a turn that a Stop hook kept open. The asks count in a row only while it is true.
    asks = input['stop_hook_active'] && old[ASKS].is_a?(Integer) ? old[ASKS] : 0
    ask = changed && asks < MAX_ASKS
    # At the limit, the script lets the stop end and keeps the old mark. So a later stop asks for the change.
    entry = changed && !ask ? own : own.merge(branch => mark).compact
    entry = entry.merge(ASKS => asks + 1) if ask
    sessions = recent(state, now).merge(session => entry.empty? ? nil : entry.merge(TIME => now)).compact
    unchanged = entry == old.reject { |key, _| key == TIME } && sessions.keys == state.keys &&
                (entry.empty? || fresh?(state[session], now))
    write_state(path, sessions) unless unchanged
    ask
  end

  # True when the session wrote its state less than REFRESH_AGE seconds before now.
  def fresh?(entry, now)
    entry.is_a?(Hash) && entry[TIME].is_a?(Integer) && now - entry[TIME] < REFRESH_AGE
  end

  # Writes a new file and renames it to the state file. So a reader never reads only a part of the state.
  def write_state(path, state)
    temp = "#{path}.#{Process.pid}"
    File.write(temp, JSON.generate(state))
    File.rename(temp, path)
  end

  def input_from(text)
    input = JSON.parse(text)
    input.is_a?(Hash) ? input : {}
  rescue JSON::ParserError
    {}
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    input = ProseClarityCheck.input_from($stdin.read)
    start = [ENV.fetch('CLAUDE_PROJECT_DIR', nil), input['cwd'], Dir.pwd].find do |dir|
      dir.is_a?(String) && !dir.empty?
    end
    result = ProseClarityCheck.decision(input, start)
    puts JSON.generate(result) if result
  rescue StandardError
    nil
  end
  exit 0
end
