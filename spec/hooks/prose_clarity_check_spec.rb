# frozen_string_literal: true

# The Stop hook of Claude Code for the clarity check of docs/ai/prose.md. It keeps a turn open one time when the
# branch has Markdown changes and the session has no earlier run on that branch. It asks again when the list or the
# content of those files changed since the last run of the session on that branch. An empty list never keeps the
# turn open. It keeps one turn open a maximum of three times in a row.
RSpec.describe 'hooks/prose-clarity-check.rb' do
  include ReviewLoopScripts

  let(:hook_path) { CAMALEON_CMS_ROOT.join('.claude/hooks/prose-clarity-check.rb').to_s }

  # Runs the hook with the input of Claude Code, in the scratch repository.
  def hook(input = {}, stdin: nil, project: dir, env: {})
    run_script(hook_path, stdin: stdin || input.to_json, env: { 'CLAUDE_PROJECT_DIR' => project }.merge(env))
  end

  # The environment with a git first on PATH that fails for the diff command, and runs the real git for each
  # other command.
  def failing_git_diff
    real = Open3.capture2('sh', '-c', 'command -v git').first.strip
    bin = File.join(File.dirname(dir), 'fake bin')
    FileUtils.mkdir_p(bin)
    File.write(File.join(bin, 'git'), <<~SH)
      #!/bin/sh
      for arg in "$@"; do [ "$arg" = diff ] && exit 128; done
      exec '#{real}' "$@"
    SH
    File.chmod(0o755, File.join(bin, 'git'))
    { 'PATH' => "#{bin}:#{ENV.fetch('PATH')}" }
  end

  def decision(result)
    JSON.parse(result.out)
  end

  before { init_repo(dir, 'README.md' => "# Title\n", 'a.rb' => "1\n") }

  it 'lets the turn end when no Markdown file changed' do
    write_files(dir, 'a.rb' => "2\n", 'notes.txt' => "text\n")
    result = hook
    expect(result.out).to eq('')
    expect(result.status).to eq(0)
  end

  it 'keeps the turn open one time for a new Markdown file, and names the file' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    result = hook
    expect(decision(result)).to include('decision' => 'block')
    expect(decision(result)['reason']).to include('docs/new.md', 'docs/ai/prose.md',
                                                  'a developer who reads the code for the first time')
    expect(result.status).to eq(0)
    expect(hook.out).to eq('')
  end

  it 'keeps the turn open for a tracked Markdown file that changed' do
    write_files(dir, 'README.md' => "# Another title\n")
    expect(decision(hook)['reason']).to include('README.md')
  end

  it 'keeps the turn open again after the Markdown changes again' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    write_files(dir, 'docs/new.md' => "Another text.\n")
    expect(decision(hook)).to include('decision' => 'block')
  end

  it 'keeps open again a turn that it kept open, when the Markdown changed in that turn' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    write_files(dir, 'docs/new.md' => "A clear text.\n")
    expect(decision(hook({ 'stop_hook_active' => true }))).to include('decision' => 'block')
    expect(hook({ 'stop_hook_active' => true }).out).to eq('')
  end

  it 'keeps one turn open a maximum of three times in a row, and asks for the change later' do
    (1..4).each do |i|
      write_files(dir, 'docs/new.md' => "Text #{i}.\n")
      result = hook({ 'stop_hook_active' => i > 1 })
      expect(result.out.empty?).to eq(i == 4)
    end
    expect(decision(hook({ 'stop_hook_active' => true }))).to include('decision' => 'block')
  end

  it 'counts the asks in a row again in a new turn' do
    (1..3).each do |i|
      write_files(dir, 'docs/new.md' => "Text #{i}.\n")
      hook({ 'stop_hook_active' => i > 1 })
    end
    write_files(dir, 'docs/new.md' => "Text 4.\n")
    expect(decision(hook)).to include('decision' => 'block')
  end

  it 'ignores the kept-open key of an earlier form, and the next write removes it' do
    state_path = File.join(dir, '.git', 'claude-prose-clarity.json')
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    state = JSON.parse(File.read(state_path))
    File.write(state_path, JSON.generate('' => state[''].merge(':kept_open' => 'main')))
    write_files(dir, 'docs/new.md' => "A clear text.\n")
    expect(decision(hook({ 'stop_hook_active' => true }))).to include('decision' => 'block')
    expect(JSON.parse(File.read(state_path))['']).not_to have_key(':kept_open')
  end

  it 'keeps open a turn that it kept open on another branch, one time for the new branch' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    git(dir, 'checkout', '-q', '-b', 'other')
    expect(decision(hook({ 'stop_hook_active' => true }))).to include('decision' => 'block')
    expect(hook({ 'stop_hook_active' => true }).out).to eq('')
  end

  it 'keeps open a turn that another Stop hook kept open, when the Markdown changed' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    expect(decision(hook({ 'stop_hook_active' => true }))).to include('decision' => 'block')
  end

  it 'asks the session that changed the Markdown, also after another session saw the change first' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    expect(decision(hook({ 'session_id' => 'other' }))).to include('decision' => 'block')
    expect(hook({ 'session_id' => 'other' }).out).to eq('')
    expect(decision(hook({ 'session_id' => 'author', 'stop_hook_active' => true }))).to include('decision' => 'block')
    expect(hook({ 'session_id' => 'author', 'stop_hook_active' => true }).out).to eq('')
  end

  it 'keeps the record of each session when eight sessions stop at one time' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    sessions = Array.new(8) { |i| "s#{i}" }
    sessions.map { |session| Thread.new { hook({ 'session_id' => session }) } }.each(&:join)
    state = JSON.parse(File.read(File.join(dir, '.git', 'claude-prose-clarity.json')))
    expect(state.keys).to match_array(sessions)
  end

  it 'removes the state of a session after 14 days, and a state in the earlier form' do
    state_path = File.join(dir, '.git', 'claude-prose-clarity.json')
    File.write(state_path, JSON.generate('old' => { 'main' => 'x', ':time' => Time.now.to_i - (15 * 86_400) },
                                         'main' => 'y'))
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook({ 'session_id' => 'new' })
    expect(JSON.parse(File.read(state_path)).keys).to eq(['new'])
  end

  it 'writes the time of a session again after one day with no change, so the state of a session that runs stays' do
    state_path = File.join(dir, '.git', 'claude-prose-clarity.json')
    set_time = lambda do |time|
      state = JSON.parse(File.read(state_path))
      File.write(state_path, JSON.generate(state.transform_values { |entry| entry.merge(':time' => time) }))
    end
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    hook
    hour_ago = Time.now.to_i - 3600
    set_time.call(hour_ago)
    expect(hook.out).to eq('')
    expect(JSON.parse(File.read(state_path))['']).to include(':time' => hour_ago)
    set_time.call(Time.now.to_i - (2 * 86_400))
    expect(hook.out).to eq('')
    expect(JSON.parse(File.read(state_path))[''][':time']).to be_within(60).of(Time.now.to_i)
  end

  it 'reads the Markdown that the branch committed after the default branch of origin' do
    git(dir, 'update-ref', 'refs/remotes/origin/master', git(dir, 'rev-parse', 'HEAD'))
    commit(dir, { 'docs/new.md' => "Text.\n" }, 'docs')
    expect(decision(hook)['reason']).to include('docs/new.md')
    expect(hook.out).to eq('')
  end

  it 'reads the default branch of origin from origin/HEAD' do
    git(dir, 'update-ref', 'refs/remotes/origin/develop', git(dir, 'rev-parse', 'HEAD'))
    git(dir, 'symbolic-ref', 'refs/remotes/origin/HEAD', 'refs/remotes/origin/develop')
    commit(dir, { 'docs/new.md' => "Text.\n" }, 'docs')
    expect(decision(hook)['reason']).to include('docs/new.md')
  end

  it 'keeps the record of the branch when git cannot list the Markdown files' do
    write_files(dir, 'README.md' => "# Another title\n")
    hook
    expect(hook({}, env: failing_git_diff).out).to eq('')
    expect(hook.out).to eq('')
  end

  it 'keeps one state for each branch' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    git(dir, 'checkout', '-q', '-b', 'other')
    expect(decision(hook)).to include('decision' => 'block')
    git(dir, 'checkout', '-q', 'main')
    expect(hook.out).to eq('')
  end

  it 'lets the turn end again after the Markdown change is gone' do
    write_files(dir, 'docs/new.md' => "Text.\n")
    hook
    File.unlink(File.join(dir, 'docs/new.md'))
    expect(hook.out).to eq('')
    write_files(dir, 'docs/new.md' => "Text.\n")
    expect(decision(hook)).to include('decision' => 'block')
  end

  it 'names ten files and the number of the other files' do
    write_files(dir, (1..12).to_h { |i| [format('docs/n%02d.md', i), "Text.\n"] })
    reason = decision(hook)['reason']
    expect(reason).to include('docs/n10.md and 2 more')
    expect(reason).not_to include('docs/n11.md')
  end

  it 'keeps the turn open for a Markdown file whose name is not valid UTF-8' do
    require hook_path
    allow(ProseClarityCheck).to receive(:git).and_call_original
    allow(ProseClarityCheck).to receive(:git).with(anything, 'ls-files', any_args).and_return(+"n\xE9.md\0")
    reason = JSON.parse(JSON.generate(ProseClarityCheck.decision({}, dir)))['reason']
    expect(reason).to include("n#{[0xFFFD].pack('U')}.md")
  end

  it 'keeps the turn open on a branch whose name is not valid UTF-8' do
    require hook_path
    allow(ProseClarityCheck).to receive(:git).and_call_original
    allow(ProseClarityCheck).to receive(:git).with(anything, 'rev-parse', '--abbrev-ref',
                                                   'HEAD').and_return(+"br\xE9\n")
    write_files(dir, 'docs/new.md' => "Text.\n")
    expect(ProseClarityCheck.decision({}, dir)).to include('decision' => 'block')
    expect(ProseClarityCheck.decision({}, dir)).to be_nil
  end

  it 'keeps the turn open for a Markdown file whose name is not ASCII, when the locale is not UTF-8' do
    write_files(dir, 'docs/café.md' => "Text.\n")
    result = hook({}, env: { 'LANG' => 'C', 'LC_ALL' => 'C' })
    expect(decision(result)['reason']).to include('docs/café.md')
  end

  it 'lets the turn end when the input is no JSON object' do
    expect(hook(stdin: 'no json').out).to eq('')
    expect(hook(stdin: '[1]').status).to eq(0)
  end

  it 'lets the turn end outside a git repository' do
    outside = File.join(File.dirname(dir), 'no repo')
    Dir.mkdir(outside)
    File.write(File.join(outside, 'new.md'), "Text.\n")
    result = hook(project: outside)
    expect(result.out).to eq('')
    expect(result.status).to eq(0)
  end
end
