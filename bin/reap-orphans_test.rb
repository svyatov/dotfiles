# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'stringio'

load File.expand_path('reap-orphans', __dir__)

class ReapOrphansTest < Minitest::Test
  HOME = '/Users/example'

  def test_parse_elapsed_seconds
    assert_equal 323, OrphanReaper.parse_duration('05:23')
    assert_equal 8045, OrphanReaper.parse_duration('02:14:05')
    assert_equal 350_625, OrphanReaper.parse_duration('4-01:23:45')
    assert_equal 37_389, OrphanReaper.parse_duration('623:09.53')
    assert_equal 7, OrphanReaper.parse_duration('0:07.14')
  end

  def test_reaps_stale_agent_browser_daemons_chrome_children_and_crashpads
    ps_output = <<~PS
      15022     1 3-22:30:00  0.0   3:31.43 #{HOME}/.bun/install/global/node_modules/agent-browser/bin/agent-browser-darwin-arm64
      15066 15022 3-22:29:59 83.6 623:09.53 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing --headless=new
      15152     1 3-22:29:59  0.0   0:00.03 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/Frameworks/Helpers/chrome_crashpad_handler
      15255 15066 3-22:29:58  0.0   0:57.10 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/Frameworks/Helpers/Google Chrome for Testing Helper (GPU)
      20001     1      05:00  0.0   0:01.00 #{HOME}/.bun/install/global/node_modules/agent-browser/bin/agent-browser-darwin-arm64
      20002 20001      05:00  1.2   0:02.00 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing --headless=new
    PS

    plan = OrphanReaper.plan(ps_output, home: HOME, max_idle_minutes: 30)

    assert_equal [15_022, 15_066, 15_152, 15_255], plan[:browser_reap].map { |p| p[:pid] }.sort
    assert_empty plan[:dev_servers]
  end

  def test_reaps_v045_scoped_package_and_bin_agent_browser_daemons
    ps_output = <<~PS
      50001     1      45:00  0.0   0:05.00 #{HOME}/.bun/install/global/node_modules/@agent-browser/cli-darwin-arm64/bin/agent-browser
      50002     1      45:00  0.0   0:05.00 #{HOME}/.bun/bin/agent-browser --daemon
    PS

    plan = OrphanReaper.plan(ps_output, home: HOME, max_idle_minutes: 30)

    assert_equal [50_001, 50_002], plan[:browser_reap].map { |p| p[:pid] }.sort
  end

  def test_reaps_runaway_agent_browser_chrome_before_idle_threshold
    ps_output = <<~PS
      30001     1      08:00  0.0   0:02.00 #{HOME}/.bun/install/global/node_modules/agent-browser/bin/agent-browser-darwin-arm64
      30002 30001      08:00  1.0   0:05.00 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing --headless=new
      30003 30002      08:00 88.5   6:40.00 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/Frameworks/Helpers/Google Chrome for Testing Helper (Renderer)
    PS

    plan = OrphanReaper.plan(ps_output, home: HOME, max_idle_minutes: 30)

    assert_equal [30_001, 30_002, 30_003], plan[:browser_reap].map { |p| p[:pid] }.sort
  end

  def test_ignores_regular_browsers_and_interactive_playwright
    ps_output = <<~PS
       4445     1 7-01:00:00  0.0   0:01.00 /Applications/1Password.app/Contents/Frameworks/Electron Framework.framework/Helpers/chrome_crashpad_handler
       5000     1 7-01:00:00  4.2  45:00.00 /Applications/Google Chrome.app/Contents/MacOS/Google Chrome
       6000  5500      45:00 12.0   2:00.00 #{HOME}/Library/Caches/ms-playwright/chromium/chrome-mac/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing
    PS

    plan = OrphanReaper.plan(ps_output, home: HOME, max_idle_minutes: 30)

    assert_empty plan[:browser_reap]
    assert_empty plan[:dev_servers]
  end

  def test_flags_orphaned_project_dev_servers_only
    ps_output = <<~PS
      42484     1 3-21:19:00  0.1   1:20.00 #{HOME}/.local/share/mise/installs/node/26.14.0/bin/node #{HOME}/Projects/nezhka/koganevgenia.com/node_modules/astro/bin/astro.mjs dev --port 4378
      42485  9999 3-21:19:00  0.1   1:20.00 #{HOME}/.local/share/mise/installs/node/26.14.0/bin/node #{HOME}/Projects/nezhka/koganevgenia.com/node_modules/vite/bin/vite.js
      42486     1      10:00  0.0   0:05.00 #{HOME}/.local/share/mise/installs/node/26.14.0/bin/node #{HOME}/Projects/app/node_modules/.bin/next dev
      42487     1 5-00:00:00  0.0   0:10.00 /opt/homebrew/opt/postgresql/bin/postgres -D /opt/homebrew/var/postgresql
      42488     1 2-00:00:00  0.0   0:30.00 #{HOME}/.local/share/mise/installs/ruby/3.4.0/bin/ruby #{HOME}/Projects/My/damenu/bin/rails server
    PS

    plan = OrphanReaper.plan(ps_output, home: HOME, max_idle_minutes: 30)

    assert_empty plan[:browser_reap]
    assert_equal [42_484, 42_488], plan[:dev_servers].map { |p| p[:pid] }.sort
  end

  def test_execute_dry_run_sends_no_signals
    ps_output = <<~PS
      15022     1 1-00:00:00  0.0   1:00.00 #{HOME}/.bun/install/global/node_modules/agent-browser/bin/agent-browser-darwin-arm64
      42484     1 1-00:00:00  0.1   1:20.00 node #{HOME}/Projects/site/node_modules/astro/bin/astro.mjs dev --port 4378
    PS

    signaled = []
    notified = []
    out = +''

    OrphanReaper.execute(
      ps_output,
      home: HOME,
      dry_run: true,
      kill_servers: false,
      signal_fn: ->(sig, pid) { signaled << [sig, pid] },
      notify_fn: ->(title, msg) { notified << [title, msg] },
      io: StringIO.new(out)
    )

    assert_empty signaled
    assert_empty notified
    assert_includes out, '[DRY RUN] Would reap browser PID 15022'
    assert_includes out, '[DRY RUN] Orphaned dev server PID 42484'
  end

  def test_execute_reaps_browsers_and_notifies_dev_servers_by_default
    ps_output = <<~PS
      15022     1 1-00:00:00  0.0   1:00.00 #{HOME}/.bun/install/global/node_modules/agent-browser/bin/agent-browser-darwin-arm64
      15066 15022 1-00:00:00 85.0 100:00.00 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing
      42484     1 1-00:00:00  0.1   1:20.00 node #{HOME}/Projects/site/node_modules/astro/bin/astro.mjs dev --port 4378
    PS

    signaled = []
    notified = []
    alive = { 15_022 => true, 15_066 => true }
    out = +''

    OrphanReaper.execute(
      ps_output,
      home: HOME,
      dry_run: false,
      kill_servers: false,
      grace_seconds: 0,
      signal_fn: lambda { |sig, pid|
        signaled << [sig, pid]
        alive[pid] = false if sig == 'TERM'
      },
      alive_fn: ->(pid) { alive[pid] },
      notify_fn: ->(title, msg) { notified << [title, msg] },
      io: StringIO.new(out)
    )

    assert_equal [%w[TERM 15022], %w[TERM 15066]], signaled.map { |s, p| [s, p.to_s] }
    assert_equal 1, notified.size
    assert_includes notified.first[1], '42484'
  end

  def test_execute_escalates_to_sigkill_for_wedged_processes_and_kills_servers_when_enabled
    ps_output = <<~PS
      15066     1 1-00:00:00 85.0 100:00.00 #{HOME}/.agent-browser/browsers/chrome-147/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing
      42484     1 1-00:00:00  0.1   1:20.00 node #{HOME}/Projects/site/node_modules/astro/bin/astro.mjs dev --port 4378
    PS

    signaled = []
    alive = { 15_066 => true, 42_484 => true }
    out = +''

    OrphanReaper.execute(
      ps_output,
      home: HOME,
      dry_run: false,
      kill_servers: true,
      grace_seconds: 0,
      signal_fn: lambda { |sig, pid|
        signaled << [sig, pid]
        alive[pid] = false if sig == 'KILL' || (sig == 'TERM' && pid == 42_484)
      },
      alive_fn: ->(pid) { alive[pid] },
      notify_fn: ->(_t, _m) {},
      io: StringIO.new(out)
    )

    assert_includes signaled, ['TERM', 15_066]
    assert_includes signaled, ['KILL', 15_066]
    assert_includes signaled, ['TERM', 42_484]
    refute_includes signaled, ['KILL', 42_484]
  end

  def test_cli_help_exits_zero
    script = File.expand_path('reap-orphans', __dir__)
    stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, '--help')

    assert status.success?, stderr
    assert_includes stdout, 'Usage: reap-orphans'
  end
end
