# Risk paths: cama_contact_form

Draft. A PR that changes a file of this list gets Fable as the model of the pass agent. The plan `docs/ai/plans/review-loop-pass-agents.md` gives the rule in "The risk paths".

The plugin takes the form of a visitor who is not signed in, with file uploads, and sends email. The list holds the files that handle that input and the files that most of its security commits changed.

## The form of the visitor

- `app/controllers/plugins/cama_contact_form/front_controller.rb`
- `app/controllers/concerns/plugins/cama_contact_form/contact_form_controller_concern.rb`
- `app/views/plugins/cama_contact_form/forms_shorcode.html.erb`

## The form settings and their markup

- `app/controllers/plugins/cama_contact_form/admin_forms_controller.rb`
- `app/models/plugins/cama_contact_form/cama_contact_form.rb`
- `app/helpers/plugins/cama_contact_form/main_helper.rb`
- `config/initializers/custom_models.rb`
