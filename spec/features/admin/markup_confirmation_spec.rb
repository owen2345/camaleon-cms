# frozen_string_literal: true

# The save scan refuses nothing from a trusted role, such as an administrator. Before the browser
# sends a form with a text editor, the confirm step asks the markup check of the server for the
# refused parts of each text editor value. A confirm dialog box lists the parts in two groups, new
# in this save and already stored, and the author decides. When the check gives no result, a warning
# dialog box says so, and the browser sends no save.
RSpec.describe 'The confirm step for refused markup', :js do
  init_site

  let(:post_type) { @site.post_types.find_by!(slug: 'post') }
  let(:iframe) { '<iframe src="https://example.com/embed"></iframe>' }
  let(:stored_post) do
    create(:post, post_type: post_type, title: 'Stored post', slug: 'stored-post', content: '<p>text</p>',
                  status: 'published')
  end
  let(:edit_post_path) { "#{cama_root_relative_path}/admin/post_type/#{post_type.id}/posts/#{stored_post.id}/edit" }
  let(:new_post_path) { "#{cama_root_relative_path}/admin/post_type/#{post_type.id}/posts/new" }
  let(:confirm_box) { '#cama_markup_check_confirm' }
  let(:warning_box) { '#cama_markup_check_warning' }

  def text(key, locale: :en, **values)
    I18n.t("camaleon_cms.admin.markup_check.#{key}", locale: locale, **values)
  end

  def part(kind, **names)
    text("parts.#{kind}", **names)
  end

  def store_content(content)
    stored_post.update_column(:content, content) # rubocop:disable Rails/SkipsModelValidations
  end

  def content_of_stored_post
    CamaleonCms::Post.find(stored_post.id).content
  end

  # Opens the form of the stored post, and waits for the text editor of the content.
  def open_post_form(path = edit_post_path)
    visit path
    expect(page).to have_css('#form-post .sl-slug-edit', visible: :all)
    expect(page).to have_css('#post_content_ifr')
    wait_until_editor_ready('post_content')
  end

  def wait_until_editor_ready(id)
    editor = "tinymce.get(#{id.to_json})"
    Timeout.timeout(10) do
      sleep 0.05 until page.evaluate_script("!!(window.tinymce && #{editor} && #{editor}.initialized)")
    end
  end

  def write_content(content)
    page.execute_script("tinymce.get('post_content').setContent(#{content.to_json})")
  end

  def expect_saved
    expect(page).to have_css('.alert-success')
  end

  # No dialog box of the confirm step is open, and none comes.
  def expect_no_dialog_box
    expect(page).to have_no_css("#{confirm_box}, #{warning_box}", visible: :all)
  end

  # The dialog box left the page. A dialog box that closes is hidden a moment before it leaves the
  # page, and the action of its button runs when it leaves.
  def expect_closed(box)
    expect(page).to have_no_css(box, visible: :all)
  end

  # Makes each request to the check action answer as `handler(options)` says. The handler returns a
  # jQuery promise, or nothing to send the request for real.
  def intercept_check_requests(handler)
    page.execute_script(<<~JS)
      window.markupCheckRequests = 0;
      (function (ajax, handler) {
        $.ajax = function (options) {
          if (!/\\/markup_check$/.test(options.url)) return ajax.apply(this, arguments);
          window.markupCheckRequests++;
          return handler(options) || ajax.apply(this, arguments);
        };
      })($.ajax, #{handler});
    JS
  end

  def check_requests
    page.evaluate_script('window.markupCheckRequests')
  end

  # Gives the block a list that gets the status of each answer of the check action.
  def with_checks_of_server
    checks = []
    subscriber = ActiveSupport::Notifications.subscribe('process_action.action_controller') do |*, payload|
      checks << payload[:status] if payload[:action] == 'markup_check'
    end
    yield checks
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  # Each draft request of the post editor is sent `wait_ms` later, so a draft save runs for that time.
  def delay_draft_requests(wait_ms)
    page.execute_script(<<~JS)
      (function (ajax) {
        $.ajax = function (options) {
          if (!/\\/drafts(\\/|$)/.test(options.url)) return ajax.apply(this, arguments);
          var self = this, args = arguments;
          setTimeout(function () { ajax.apply(self, args); }, #{wait_ms});
          return $.Deferred().promise();
        };
      })($.ajax);
    JS
  end

  before { admin_sign_in }

  describe 'the content of a post' do
    it 'asks an administrator to confirm an added iframe element, and stores nothing before the answer' do
      open_post_form
      write_content("#{iframe}<p>text</p>")

      click_button 'Update'

      expect(page).to have_css(confirm_box, text: text(:confirm_title))
      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_value', text: 'Content')
        expect(page).to have_css('.cama_markup_check_new', text: text(:new_parts))
        expect(page).to have_css('.cama_markup_check_new li', text: part(:element, element: 'iframe'), exact_text: true)
        expect(page).to have_no_css('.cama_markup_check_stored')
        expect(page).to have_button(text(:save_anyway))
        expect(page).to have_button(text(:back_to_editor))
      end
      expect(content_of_stored_post).to eq('<p>text</p>')
    end

    it 'asks also when only the title changes and the stored content holds the iframe element' do
      store_content("#{iframe}<p>text</p>")
      open_post_form
      fill_in 'post_title', with: 'Changed title'

      click_button 'Update'

      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_stored', text: text(:stored_parts))
        expect(page).to have_css('.cama_markup_check_stored li', text: part(:element, element: 'iframe'))
        expect(page).to have_no_css('.cama_markup_check_new')
      end
    end

    it 'lists an added event handler as new and the stored iframe element as stored' do
      store_content("#{iframe}<p>text</p>")
      open_post_form
      write_content("#{iframe}<p onclick=\"x()\">text</p>")

      click_button 'Update'

      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_new li', text: part(:attribute, name: 'onclick', element: 'p'))
        expect(page).to have_css('.cama_markup_check_stored li', text: part(:element, element: 'iframe'))
      end
    end

    it 'opens no dialog box for a save with no refused markup, and stores the save' do
      open_post_form
      write_content('<p>new text</p>')

      click_button 'Update'

      expect_saved
      expect(content_of_stored_post).to eq('<p>new text</p>')
      expect_closed(confirm_box)
    end

    it 'lists the iframe element of a new post as a new part' do
      open_post_form(new_post_path)
      fill_in 'post_title', with: 'New post with an embed'
      write_content("#{iframe}<p>text</p>")
      page.execute_script("$(\"#form-post input[name='categories[]']:first\").prop('checked', true)")

      click_button 'Create'

      expect(page).to have_css("#{confirm_box} .cama_markup_check_new li", text: part(:element, element: 'iframe'))
      expect(CamaleonCms::Post.where(title: 'New post with an embed')).not_to exist
    end

    it 'opens no dialog box for refused markup in the summary, which no text editor writes' do
      open_post_form
      fill_in 'post_summary', with: iframe

      click_button 'Update'

      expect_saved
      expect(CamaleonCms::Post.find(stored_post.id).get_meta('summary')).to eq(iframe)
    end

    it 'shows a name with a markup character as text, and adds no element to the page' do
      open_post_form
      intercept_check_requests(<<~JS)
        function () {
          return $.Deferred().resolve({refused: [{kind: 'content', 'new': ['the "a<b" attribute of <img src=x onerror="window.injected = 1">'], stored: [], more: '<i>more</i>'}]}).promise();
        }
      JS

      click_button 'Update'

      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_new li', text: 'the "a<b" attribute of <img src=x')
        expect(page).to have_css('.cama_markup_check_more', text: '<i>more</i>')
        expect(page).to have_no_css('img, i')
      end
      expect(page.evaluate_script('window.injected')).to be_nil
    end
  end

  describe 'a form with more than one value, and the form of a draft buffer' do
    it 'lists the refused parts of the content and of an editor field below the label of each' do
      post_type.add_field({ 'name' => 'Intro', 'slug' => 'intro' }, { 'field_key' => 'editor' })
      open_post_form
      expect(page).to have_css('.c-field-editor iframe')
      intro_id = page.evaluate_script("$('.c-field-editor textarea.input-value').attr('id')")
      wait_until_editor_ready(intro_id)
      write_content("#{iframe}<p>text</p>")
      page.execute_script("tinymce.get(#{intro_id.to_json}).setContent('<p onclick=\"x()\">intro</p>')")

      click_button 'Update'

      within(confirm_box) do
        values = all('.cama_markup_check_value')
        expect(values.map { |value| value.find('h4').text }).to eq(%w[Content Intro])
        expect(values[0]).to have_css('li', text: part(:element, element: 'iframe'))
        expect(values[1]).to have_css('li', text: part(:attribute, name: 'onclick', element: 'p'))
      end
    end

    # A translated field is one hidden textarea and one copy of it for each language. Each copy has a
    # text editor of its own, and the hidden textarea holds the value that the form sends.
    it 'checks the content of a second language of a translated field, and stores it after "Save anyway"' do
      @site.set_meta('languages_site', %w[en es])
      visit edit_post_path
      expect(page).to have_css('#form-post .sl-slug-edit', visible: :all)
      spanish = '.tinymce_textarea.translate-item[data-translation_l="es"]'
      expect(page).to have_css(spanish, visible: :all)
      spanish_id = page.evaluate_script("$(#{spanish.to_json}).attr('id')")
      wait_until_editor_ready(spanish_id)
      page.execute_script("tinymce.get(#{spanish_id.to_json}).setContent(#{"#{iframe}<p>texto</p>".to_json})")

      find('#form-post input[type="submit"]', match: :first).click

      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_value', count: 1)
        expect(page).to have_css('.cama_markup_check_value h4', text: 'Content')
        expect(page).to have_css('.cama_markup_check_new li', text: part(:element, element: 'iframe'))
        click_button text(:save_anyway)
      end
      expect_saved
      expect(content_of_stored_post).to match(%r{<!--:es-->.*<iframe src="https://example\.com/embed".*<!--:-->}m)
    end

    it 'compares the content of a draft buffer with the stored content of its post' do
      buffer = create(:post, post_type: post_type, title: 'Stored post', content: '<p>text</p>',
                             status: 'draft_child', post_parent: stored_post.id)
      buffer.update_column(:content, "#{iframe}<p>text</p>") # rubocop:disable Rails/SkipsModelValidations
      open_post_form("#{cama_root_relative_path}/admin/post_type/#{post_type.id}/posts/#{buffer.id}/edit")

      find('#form-post input[type="submit"]', match: :first).click

      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_new li', text: part(:element, element: 'iframe'))
        expect(page).to have_no_css('.cama_markup_check_stored')
      end
      expect(content_of_stored_post).to eq('<p>text</p>')
    end
  end

  describe 'the two buttons of the confirm dialog box' do
    it 'stores the content as the text editor holds it after "Save anyway"' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      click_button 'Update'

      within(confirm_box) { click_button text(:save_anyway) }

      expect_saved
      expect(content_of_stored_post).to include('<iframe src="https://example.com/embed"')
      expect_closed(confirm_box)
    end

    it 'stores nothing and keeps each edit after "Back to the editor"' do
      open_post_form
      fill_in 'post_title', with: 'Title of the edit'
      write_content("#{iframe}<p>text</p>")
      click_button 'Update'

      within(confirm_box) { click_button text(:back_to_editor) }

      expect_closed(confirm_box)
      expect(page).to have_field('post_title', with: 'Title of the edit')
      expect(page.evaluate_script("tinymce.get('post_content').getContent()")).to include('<iframe')
      stored = CamaleonCms::Post.find(stored_post.id)
      expect([stored.title, stored.content]).to eq(['Stored post', '<p>text</p>'])
    end

    it 'asks again at the next save after "Back to the editor"' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      click_button 'Update'
      within(confirm_box) { click_button text(:back_to_editor) }
      expect_closed(confirm_box)

      click_button 'Update'

      expect(page).to have_css("#{confirm_box} .cama_markup_check_new li", text: part(:element, element: 'iframe'))
    end

    it 'asks again at the next save of a confirmed value, and lists the part as stored' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      click_button 'Update'
      within(confirm_box) { click_button text(:save_anyway) }
      expect_saved
      open_post_form
      fill_in 'post_title', with: 'Second save'

      click_button 'Update'

      expect(page).to have_css("#{confirm_box} .cama_markup_check_stored li", text: part(:element, element: 'iframe'))
    end

    it 'stays open with no time limit, and has no button to close it but the two' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      page.execute_script('CamaMarkupCheck.wait_ms = 300')
      click_button 'Update'
      expect(page).to have_css(confirm_box)

      find('body').send_keys(:escape)
      sleep 1

      expect(page).to have_css(confirm_box)
      expect(page).to have_css("#{confirm_box} button", count: 2)
      expect(content_of_stored_post).to eq('<p>text</p>')
    end
  end

  describe 'a custom field of the editor kind' do
    let(:category) do
      post_type.add_custom_field_group({ name: 'Category fields', slug: 'cat-confirm' }, 'Category')
               .add_manual_field({ name: 'Intro', slug: 'intro' }, { field_key: 'editor' })
      post_type.categories.create!(name: 'Confirm cat', slug: 'confirm-cat')
    end
    let(:edit_category_path) do
      "#{cama_root_relative_path}/admin/post_type/#{post_type.id}/categories/#{category.id}/edit"
    end

    # Opens the form of the category, and waits for the text editor of the field.
    def open_category_form
      visit edit_category_path
      expect(page).to have_css('.c-field-editor iframe')
      @intro_id = page.evaluate_script("$('.c-field-editor textarea.input-value').attr('id')")
      wait_until_editor_ready(@intro_id)
    end

    it 'asks to confirm an added event handler, and names the field' do
      open_category_form
      page.execute_script("tinymce.get(#{@intro_id.to_json}).setContent('<p onclick=\"x()\">intro</p>')")

      click_button 'Submit'

      within(confirm_box) do
        expect(page).to have_css('.cama_markup_check_value', text: 'Intro')
        expect(page).to have_css('.cama_markup_check_new li', text: part(:attribute, name: 'onclick', element: 'p'))
      end
      expect(category.reload.get_field_values('intro')).to eq([])
    end

    it 'stores the value of the field after "Save anyway"' do
      open_category_form
      page.execute_script("tinymce.get(#{@intro_id.to_json}).setContent('<p onclick=\"x()\">intro</p>')")
      click_button 'Submit'

      within(confirm_box) { click_button text(:save_anyway) }

      expect_saved
      expect(category.reload.get_field_values('intro')).to eq(['<p onclick="x()">intro</p>'])
    end
  end

  describe 'a check with no result' do
    it 'opens a warning dialog box with no button to save, and stores nothing, when the check answers with an error' do
      open_post_form
      write_content('<p>new text</p>')
      intercept_check_requests("function () { return $.Deferred().reject({status: 500}, 'error').promise(); }")

      click_button 'Update'

      within(warning_box) do
        expect(page).to have_text(text(:warning_title))
        expect(page).to have_text(text(:warning_message))
        expect(page).to have_button(text(:try_again))
        expect(page).to have_button(text(:back_to_editor))
        expect(page).to have_no_button(text(:save_anyway))
        expect(page).to have_button(count: 2)
      end
      expect(page).to have_no_css('#cama_custom_loading')
      expect(content_of_stored_post).to eq('<p>text</p>')
    end

    it 'opens the warning dialog box when the answer is no JSON' do
      open_post_form
      allow_any_instance_of(CamaleonCms::AdminController).to receive(:markup_check) do |controller|
        controller.render html: '<html><body>Sign in</body></html>'.html_safe
      end

      click_button 'Update'

      expect(page).to have_css(warning_box, text: text(:warning_title))
      expect(content_of_stored_post).to eq('<p>text</p>')
    end

    it 'opens the warning dialog box when the server refuses the reference' do
      open_post_form
      page.execute_script("$('#post_content').attr('data-cama-markup-check', 'changed')")

      click_button 'Update'

      expect(page).to have_css(warning_box, text: text(:warning_title))
    end

    it 'opens the warning dialog box when the check does not answer in the time limit' do
      open_post_form
      write_content('<p>new text</p>')
      page.execute_script('CamaMarkupCheck.wait_ms = 300')
      allow_any_instance_of(CamaleonCms::AdminController).to receive(:markup_check) do |controller|
        sleep 1.5
        controller.render json: { refused: [] }
      end

      click_button 'Update'

      expect(page).to have_css('#cama_custom_loading')
      expect(page).to have_css(warning_box, text: text(:warning_title))
      expect(page).to have_no_css('#cama_custom_loading')
      sleep 1.5
      expect(content_of_stored_post).to eq('<p>text</p>')
    end

    it 'stores the save after "Try again", when the second check finds no refused part' do
      open_post_form
      write_content('<p>new text</p>')
      intercept_check_requests(<<~JS)
        function () {
          if (window.markupCheckRequests == 1) return $.Deferred().reject({status: 500}, 'error').promise();
        }
      JS
      click_button 'Update'

      within(warning_box) { click_button text(:try_again) }

      expect_saved
      expect(content_of_stored_post).to eq('<p>new text</p>')
    end

    it 'opens the confirm dialog box after "Try again", when the second check finds a refused part' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      intercept_check_requests(<<~JS)
        function () {
          if (window.markupCheckRequests == 1) return $.Deferred().reject({status: 500}, 'error').promise();
        }
      JS
      click_button 'Update'

      within(warning_box) { click_button text(:try_again) }

      expect(page).to have_css("#{confirm_box} .cama_markup_check_new li", text: part(:element, element: 'iframe'))
      expect_closed(warning_box)
      expect(check_requests).to eq(2)
    end

    it 'opens the warning dialog box again after "Try again", when the check still gives no result' do
      open_post_form
      intercept_check_requests("function () { return $.Deferred().reject({status: 500}, 'error').promise(); }")
      click_button 'Update'

      within(warning_box) { click_button text(:try_again) }

      Timeout.timeout(10) { sleep 0.05 until check_requests == 2 }
      expect(page).to have_css(warning_box, text: text(:warning_title))
    end

    it 'stores nothing and keeps each edit after "Back to the editor"' do
      open_post_form
      fill_in 'post_title', with: 'Title of the edit'
      intercept_check_requests("function () { return $.Deferred().reject({status: 500}, 'error').promise(); }")
      click_button 'Update'

      within(warning_box) { click_button text(:back_to_editor) }

      expect_closed(warning_box)
      expect(page).to have_field('post_title', with: 'Title of the edit')
      expect(CamaleonCms::Post.find(stored_post.id).title).to eq('Stored post')
    end
  end

  describe 'a submit that another script sends or stops' do
    it 'checks a submit that a script sends with the trigger of jQuery, as the "Save pending" link does' do
      open_post_form
      write_content("#{iframe}<p>text</p>")

      page.execute_script("$('#form-post').submit()")

      expect(page).to have_css("#{confirm_box} .cama_markup_check_new li", text: part(:element, element: 'iframe'))
      expect(content_of_stored_post).to eq('<p>text</p>')
      within(confirm_box) { click_button text(:save_anyway) }
      expect_saved
      expect(content_of_stored_post).to include('<iframe')
    end

    it 'asks one time when the post editor holds the confirmed submit until a draft save returns' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      delay_draft_requests(4000)
      page.execute_script('App_post.submit_wait_ms = 20000; App_post.save_draft_ajax(null, false);')

      with_checks_of_server do |checks|
        click_button 'Update'
        within(confirm_box) { click_button text(:save_anyway) }

        # The post editor holds the submit under the wait overlay, and sends it again after the draft save.
        expect(page).to have_css('#cama_custom_loading')
        expect(page).to have_css('.alert-success', wait: 15)
        expect(checks).to eq([200])
      end
      expect_closed(confirm_box)
      expect(content_of_stored_post).to include('<iframe')
    end

    it 'checks the form of a page that loads in place, as camaleon_admin_ajax loads it' do
      visit "#{cama_root_relative_path}/admin/post_type/#{post_type.id}/posts"
      expect(page).to have_css('#admin_content')
      page.execute_script(<<~JS)
        $.get(#{edit_post_path.to_json}, { cama_ajax_request: true }, function (res) {
          window.onbeforeunload = null;
          $('#admin_content').replaceWith(res);
          $('#admin_content').attr('data-loaded-in-place', 'true');
        });
      JS
      expect(page).to have_css('#admin_content[data-loaded-in-place]', wait: 10)
      expect(page).to have_css('#post_content_ifr')
      wait_until_editor_ready('post_content')
      write_content("#{iframe}<p>text</p>")

      click_button 'Update'

      expect(page).to have_css("#{confirm_box} .cama_markup_check_new li", text: part(:element, element: 'iframe'))
      within(confirm_box) { click_button text(:save_anyway) }
      expect_saved
      expect(content_of_stored_post).to include('<iframe')
    end

    # camaleon_admin_ajax sends the form itself from a listener on the body, and the page stays.
    it 'gives the submit to a listener on the body only after the answer of the author, and one time' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      page.execute_script(<<~JS)
        window.bodySubmits = 0;
        $('body').on('submit', 'form#form-post', function () { window.bodySubmits++; return false; });
      JS

      click_button 'Update'

      expect(page).to have_css(confirm_box)
      expect(page.evaluate_script('window.bodySubmits')).to eq(0)
      within(confirm_box) { click_button text(:save_anyway) }
      expect_closed(confirm_box)
      sleep 0.5
      expect(page.evaluate_script('window.bodySubmits')).to eq(1)
      expect(content_of_stored_post).to eq('<p>text</p>')
    end

    it 'opens no dialog box and sends no check for the draft save of the post editor' do
      open_post_form
      write_content("#{iframe}<p>text</p>")

      with_checks_of_server do |checks|
        page.execute_script(<<~JS)
          App_post.save_draft_ajax(function () { $('body').attr('data-draft-saved', 'true'); }, false);
        JS

        expect(page).to have_css('body[data-draft-saved]')
        expect(checks).to eq([])
      end
      expect_no_dialog_box
      expect(CamaleonCms::Post.where(status: 'draft_child',
                                     post_parent: stored_post.id).pick(:content)).to include('<iframe')
      expect(content_of_stored_post).to eq('<p>text</p>')
    end
  end

  describe 'a role that the save scan does not trust' do
    before do
      @site.user_roles.find_by(slug: 'editor')
           .set_meta("_post_type_#{@site.id}", edit: [post_type.id], edit_other: [post_type.id],
                                               edit_publish: [post_type.id], publish: [post_type.id])
      create(:user, role: 'editor', site: @site, username: 'confirm_editor')
      admin_sign_in('confirm_editor', '12345678')
    end

    it 'gets no dialog box and no check, and the save fails with the error of the content gate' do
      open_post_form
      write_content("#{iframe}<p>text</p>")
      expect(page).to have_no_css('textarea[data-cama-markup-check]', visible: :all)

      with_checks_of_server do |checks|
        click_button 'Update'

        expect(page).to have_text(I18n.t('camaleon_cms.admin.post.message.content_rejected'))
        expect(checks).to eq([])
      end
      expect_no_dialog_box
      expect(content_of_stored_post).to eq('<p>text</p>')
    end
  end

  describe 'the admin language' do
    before { @site.set_admin_language('es') }

    after { I18n.locale = I18n.default_locale }

    it 'shows the title, the lists and the buttons of the confirm dialog box in Spanish' do
      store_content("#{iframe}<p>text</p>")
      open_post_form
      write_content("#{iframe}<p onclick=\"x()\">text</p>")

      find('#form-post input[type="submit"]', match: :first).click

      within(confirm_box) do
        expect(page).to have_text(text(:confirm_title, locale: :es))
        expect(page).to have_css('.cama_markup_check_new', text: text(:new_parts, locale: :es))
        expect(page).to have_css('.cama_markup_check_new li',
                                 text: text('parts.attribute', locale: :es, name: 'onclick', element: 'p'))
        expect(page).to have_css('.cama_markup_check_stored', text: text(:stored_parts, locale: :es))
        expect(page).to have_button(text(:save_anyway, locale: :es))
        expect(page).to have_button(text(:back_to_editor, locale: :es))
      end
    end
  end
end
