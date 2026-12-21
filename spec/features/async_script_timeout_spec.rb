# frozen_string_literal: true

# The Selenium driver of Capybara sets the script timeout of the browser for an async script. Without the
# patch of spec/support/async_script_timeout.rb, each later script of the session kept that timeout.
RSpec.describe 'The script timeout of the browser', :js do
  it 'is the same after an async script' do
    timeouts = page.driver.browser.manage.timeouts
    before = timeouts.script
    timeouts.script = 25

    page.evaluate_async_script('arguments[0]()')

    expect(timeouts.script).to eq(25)
  ensure
    timeouts.script = before if before
  end
end
