# frozen_string_literal: true

# For an async script, the Selenium driver of Capybara sets the script timeout of the browser to
# Capybara.default_max_wait_time, and leaves it there. Each later script of the session then had that
# timeout, which is 2 seconds. On a busy machine, a script that reads much markup takes longer, and its
# example stopped with a ScriptTimeoutError. This patch puts the timeout back after the async script.
module CamaAsyncScriptTimeout
  def evaluate_async_script(...)
    timeouts = browser.manage.timeouts
    before = timeouts.script
    super
  ensure
    timeouts.script = before if before
  end
end

Capybara::Selenium::Driver.prepend(CamaAsyncScriptTimeout)
