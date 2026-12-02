# Risk paths: camaleon-post-clone

Draft. A PR that changes a file of this list gets Fable as the model of the pass agent. The plan `docs/ai/plans/review-loop-pass-agents.md` gives the rule in "The risk paths".

The plugin copies a post with its content, its terms and its custom field values, and it saves its own settings. The list holds the files that do that, and the file that declares the hooks and the permissions of the plugin.

- `app/controllers/plugins/camaleon_post_clone/admin_controller.rb`
- `app/helpers/plugins/camaleon_post_clone/main_helper.rb`
- `config/camaleon_plugin.json`
