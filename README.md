# Moonlit Sandfox

Rails 8.1 on Ruby 4.0, developed in Docker: a `web` container (your code, bind-mounted
at `/rails`) and a `mysql` container. Nothing Ruby-related needs to be installed on Windows.

## First-time setup

```sh
docker compose up -d                              # build + start web and mysql
docker compose exec web bin/setup --skip-server   # install gems, create databases
docker compose exec web bin/dev                   # server on http://localhost:3000
```

Gems live in the `bundle` volume and the database in `mysql-data`, so both survive
`docker compose down`. `docker compose down -v` wipes them.

## RubyMine

1. **Settings → Languages & Frameworks → Ruby Interpreters → + → Remote Interpreter
   or Version Manager → Docker Compose.** Configuration file: `compose.yaml`, service: `web`.
2. Select the new interpreter as the project SDK. RubyMine maps the project root to
   `/rails` from the volume definition and indexes the gems from the container.
3. **Settings → Build, Execution, Deployment → Docker → Docker Compose interpreter
   (or in each run configuration's Docker Compose section): choose
   "Connect to existing container (docker compose exec)"**. RubyMine then runs
   server, tests, rake tasks, `rails console` and the debugger inside the running `web`
   container instead of starting a new one each time.
4. For the Rails server run configuration, set IP address `0.0.0.0`, port `3000`.
5. Database tool window: MySQL on `localhost:3306`, user `root`, no password.
   (Set `MYSQL_HOST_PORT` in a `.env` file if 3306 is taken on Windows.)

## Tests

The suite uses RSpec. Run everything except system specs with:

```sh
docker compose exec web bin/rspec --exclude-pattern "spec/system/**/*_spec.rb"
```

Lint with `docker compose exec web bin/rubocop` (RuboCop with the Rails, RSpec,
RSpec Rails, Capybara and Performance plugins; config in `.rubocop.yml`).

### System specs

They run Chrome in a separate Selenium container:

```sh
docker compose --profile system-tests up -d
docker compose exec web bin/rspec spec/system
```
