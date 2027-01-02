source 'https://rubygems.org'

# Load environment variables
gem 'dotenv', require: 'dotenv/load'

gem 'rails', '8.1.4.1'

gem 'appsignal'
gem 'bcrypt'
gem 'bootsnap', require: false
gem 'connection_pool'
gem 'csv'
gem 'daemons'
gem 'delayed_job_active_record'
gem 'delayed-web'
gem 'devise'
gem 'faker', require: false
gem 'faraday'
gem 'faraday-follow_redirects'
gem 'faraday-net_http_persistent'
gem 'image_processing'
gem 'jbuilder'
gem 'json'
gem 'lograge'
gem 'logstash-logger'
gem 'maxminddb'
gem 'mini_magick'
gem 'net-http-persistent'
gem 'nokogiri'
gem 'openai'
gem 'pg'
gem 'propshaft'
gem 'puma'
gem 'rake'
gem 'redcarpet'
gem 'ruby-vips'
gem 'sass-embedded'
gem 'scrypt'
gem 'slack-notifier'
gem 'solid_cache'
gem 'textacular'
gem 'webrick'
gem 'whenever'
gem 'will_paginate'

gem 'omniauth'
gem 'omniauth-rails_csrf_protection'
gem 'omniauth-saml'
gem 'openssl'

gem 'aws-sdk-bedrockruntime'
gem 'aws-sdk-cloudwatchlogs'
gem 'aws-sdk-codedeploy'
gem 'aws-sdk-s3'

group :development do
  gem 'foreman'
end

group :development, :test do
  gem 'brakeman', require: false
  gem 'bundler-audit', require: false
  gem 'pry'
  gem 'rspec-rails'
  gem 'simplecov'
end

group :test do
  gem 'capybara'
  gem 'cucumber-rails', require: false
  gem 'database_cleaner'
  gem 'email_spec'
  gem 'factory_bot_rails'
  gem 'launchy'
  # multi_test 2.0 removed the Minitest autorun shim that cucumber-rails 4.2
  # relies on, so Minitest runs after cucumber and fails the build.
  # Remove once fixed upstream:
  #   https://github.com/cucumber/multi_test/issues/143
  #   https://github.com/cucumber/cucumber-rails/issues/629
  gem 'multi_test', '~> 1.1'
  gem 'rails-controller-testing'
  gem 'selenium-webdriver'
  gem 'shoulda-matchers'
  gem 'webmock'
  gem 'vcr'
end
