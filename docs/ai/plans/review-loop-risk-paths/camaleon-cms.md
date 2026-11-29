# Risk paths: camaleon-cms

Draft. A PR that changes a file of this list gets Fable as the model of the pass agent. The plan `docs/ai/plans/review-loop-pass-agents.md` gives the rule in "The risk paths".

The first 18 patterns come from a test on the merged PRs. Each of them changed in a `security/` PR at least two times as often as in another PR. The user added the last four files, which are security mechanisms that other PRs change often.

The test used 57 `security/` PRs and the newest 150 other PRs. The 18 patterns match 28 of the `security/` PRs and 16 of the other PRs. The whole list matches 33 and 29.

## Content scan

- `lib/camaleon_cms/unsafe_markup.rb`
- `lib/camaleon_cms/content_security.rb`
- `lib/camaleon_cms/svg_content_checker.rb`
- `app/models/concerns/camaleon_cms/content_shortcode_gate.rb`
- `lib/tasks/unsafe_stored_*.rake`

## Uploads

- `lib/camaleon_cms/uploader_content_security.rb`
- `lib/camaleon_cms/uploader_path_security.rb`
- `lib/camaleon_cms/uploader_pipeline.rb`
- `lib/camaleon_cms/uploader_image_processing.rb`
- `lib/camaleon_cms/media_security_headers.rb`
- `app/controllers/concerns/camaleon_cms/runtime_uploader_concern.rb`

## Sign-in and sessions

- `app/views/camaleon_cms/admin/sessions/*`
- `lib/camaleon_cms/setup_token.rb`
- `lib/camaleon_cms/captcha_image_generation.rb`
- `app/controllers/concerns/camaleon_cms/session*_concern.rb`
- `app/controllers/concerns/camaleon_cms/runtime_captcha_image_concern.rb`

## Users and roles

- `app/controllers/camaleon_cms/admin/users_controller.rb`
- `app/controllers/camaleon_cms/admin/user_roles_controller.rb`

## Added by the user

- `app/models/camaleon_cms/ability.rb`
- `app/controllers/camaleon_cms/admin/sessions_controller.rb`
- `app/helpers/camaleon_cms/session_helper.rb`
- `lib/camaleon_cms/multipart_encoding_guard.rb`
