# frozen_string_literal: true

# System specs run headless Chrome. Inside the Docker dev environment
# (see compose.yaml) Chrome lives in the separate selenium container and
# reaches the app under test on the web container at CAPYBARA_SERVER_PORT.
if ENV['CAPYBARA_SERVER_PORT']
  Capybara.server_host = 'web'
  Capybara.server_port = Integer(ENV.fetch('CAPYBARA_SERVER_PORT'))
end

RSpec.configure do |config|
  config.before(:each, type: :system) do
    if ENV['SELENIUM_HOST'] && ENV['CAPYBARA_SERVER_PORT']
      driven_by :selenium, using: :headless_chrome, screen_size: [1400, 1400], options: {
        browser: :remote,
        url: "http://#{ENV.fetch('SELENIUM_HOST')}:4444"
      }
    else
      driven_by :selenium, using: :headless_chrome, screen_size: [1400, 1400]
    end
  end
end
