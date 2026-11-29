# Risk paths: camaleon_website

Draft. A PR that changes a file of this list gets Fable as the model of the pass agent. The plan `docs/ai/plans/review-loop-pass-agents.md` gives the rule in "The risk paths".

The repository is a private host app with its own plugins and themes. It has few security commits, so the list comes from its code. It holds the store plugin, the controllers that take the input of a visitor, the theme files that print that input, and the configuration.

## The store plugin

- `app/apps/plugins/store/*_controller.rb`
- `app/apps/plugins/store/models/*`
- `app/apps/plugins/store/config/initializer.rb`

## The other plugins

- `app/apps/plugins/*/front_controller.rb`
- `app/apps/plugins/*/admin_controller.rb`
- `lib/tasks/camaleon_cleaner.rake`

## The themes

- `app/apps/themes/*/main_helper.rb`
- `app/apps/themes/*/front_controller.rb`
- `app/apps/themes/*/views/search.html.erb`
- `app/apps/themes/*/views/docs_search.html.erb`

## Configuration

- `config/application.rb`
- `config/environments/production.rb`
- `config/initializers/*`
- `config/routes.rb`
- `config/credentials.yml.enc`
- `config/credentials/*`
- `config/storage.yml`
- `app/controllers/application_controller.rb`
- `lib/plugin_routes.rb`
