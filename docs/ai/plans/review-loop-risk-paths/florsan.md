# Risk paths: florsan

Draft. A PR that changes a file of this list gets Fable as the model of the pass agent. The plan `docs/ai/plans/review-loop-pass-agents.md` gives the rule in "The risk paths".

The repository is a host app with one theme. It has no security commit yet, so the list comes from its code. It holds the configuration that protects the app, and the theme files that print the input of a visitor.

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

## The theme

- `app/apps/themes/*/main_helper.rb`
- `app/apps/themes/*/views/search.html.erb`
- `app/apps/themes/*/views/partials/_search_form.html.erb`
- `app/apps/themes/*/views/partials/_comments.html.erb`
- `app/apps/themes/*/views/partials/_comments_list.html.erb`
- `app/apps/themes/*/views/partials/_forms.html.erb`
