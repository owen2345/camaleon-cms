#!/usr/bin/env ruby
# frozen_string_literal: true

# The Stop hook of Claude Code for the clarity check of docs/ai/prose.md. Claude Code runs it when Claude
# wants to end a turn, and gives it a JSON object on the standard input.
#
# The script lists the Markdown files that the branch changes: each file that differs from the default branch
# of origin, and each file that git does not track. When that list or the content of a file changed since the
# last run, the script prints a "block" decision. Claude Code then keeps the turn open, and gives the reason
# to Claude. The script asks one time for each change: it keeps the last state of each branch in the git folder.
#
# After an error the script prints nothing and exits with 0, so it never keeps a turn open by mistake. It uses
# only the syntax of Ruby 2.6, the system Ruby of macOS, because a hook does not always get the Ruby of the project.

require 'digest'
require 'json'
require 'open3'

module ProseClarityCheck
  STATE_FILE = 'claude-prose-clarity.json'
  # The key of the state that is true when the last run kept the turn open. No branch name has a colon.
  KEPT_OPEN = ':kept_open'
  # The largest number of file names in the reason.
  NAMED_FILES = 10
  REASON = <<~TEXT.tr("\n", ' ').strip
    Markdown files of this branch changed: %<files>s.
    A pass of the Markdown gate is no clarity check.
    Before you end the turn, do the clarity check of docs/ai/prose.md ("The clarity check").
    Read each sentence that you added or changed alone, as a developer who sees the text for the first time.
    Use the plain name of each thing, or define your own term one time.
    Count again each number that the text states.
    If you changed none of these files in this turn, end the turn again.
  TEXT

  module_function

  # The output of a git command in the repository, or nil when git fails.
  def git(root, *args)
    out, status = Open3.capture2('git', '--no-optional-locks', '-C', root, *args, err: File::NULL)
    out if status.success?
  rescue SystemCallError
    nil
  end

  # The commit where the branch left the default branch of origin, or HEAD when origin has no such branch.
  def base(root)
    default = git(root, 'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD')
    [default&.strip, 'origin/master', 'origin/main'].compact.each do |branch|
      commit = git(root, 'merge-base', 'HEAD', branch)
      return commit.strip if commit
    end
    'HEAD'
  end

  def changed_files(root)
    changed = git(root, 'diff', '--name-only', '-z', base(root), '--', '*.md').to_s.split("\0")
    untracked = git(root, 'ls-files', '--others', '--exclude-standard', '-z', '--', '*.md').to_s.split("\0")
    (changed + untracked).uniq.sort
  end

  # One digest of the names and the content of the files.
  def fingerprint(root, files)
    entries = files.map do |file|
      path = File.join(root, file)
      "#{file}\0#{File.file?(path) ? Digest::SHA256.file(path).hexdigest : 'deleted'}"
    end
    Digest::SHA256.hexdigest(entries.join("\n"))
  end

  def state_path(root)
    path = git(root, 'rev-parse', '--git-path', STATE_FILE)
    File.expand_path(path.strip, root) if path
  end

  def read_state(path)
    state = JSON.parse(File.read(path))
    state.is_a?(Hash) ? state : {}
  rescue SystemCallError, JSON::ParserError
    {}
  end

  def named(files)
    rest = files.size - NAMED_FILES
    names = files.first(NAMED_FILES).join(', ')
    rest > 0 ? "#{names} and #{rest} more" : names
  end

  # The decision for the input of the hook: a Hash to print, or nil to let the turn end. start is a folder of
  # the repository.
  def decision(input, start)
    root = git(start, 'rev-parse', '--show-toplevel')
    root &&= root.strip
    path = root && state_path(root)
    return unless path

    branch = git(root, 'rev-parse', '--abbrev-ref', 'HEAD').to_s.strip
    files = changed_files(root)
    mark = files.empty? ? nil : fingerprint(root, files)
    state = read_state(path)
    # stop_hook_active is true in a turn that a Stop hook kept open. The script does not ask twice, but it asks
    # in a turn that another Stop hook kept open, such as the hook of a goal.
    kept_open = input['stop_hook_active'] && state[KEPT_OPEN] == true
    ask = !mark.nil? && state[branch] != mark && !kept_open
    new_state = state.merge(branch => mark, KEPT_OPEN => ask || nil).compact
    File.write(path, JSON.generate(new_state)) unless new_state == state
    return unless ask

    { 'decision' => 'block', 'reason' => format(REASON, files: named(files)) }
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
