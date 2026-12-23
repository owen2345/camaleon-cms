# frozen_string_literal: true

# The media plugin of TinyMCE keeps the content of a media element as text. With its HTML filter on,
# the plugin removes scripts and on* attributes from that text, and writes style attributes again.
# The text editors of Camaleon turn the filter off, so that a round trip through the editor keeps
# this text.
RSpec.describe 'Media content in the text editor of a post', :js do
  let(:post_type_id) { CamaleonCms::Site.first.post_types.where(slug: :post).pick(:id) }
  let(:media_content) do
    '<source src="a.mp4" onerror="window.top.camaMediaRan = 1">' \
      '<script>window.top.camaMediaRan = 2;</script>' \
      '<span style="color:red">b</span>'
  end
  # The content that the editor returns for a paragraph and a video element with media_content, when
  # the filter is on.
  let(:filtered_video) do
    '<p>a</p>' \
      "\n<p><video controls=\"controls\" width=\"300\" height=\"150\"><source src=\"a.mp4\" />" \
      'window.top.camaMediaRan = 2;<span style="color: red;">b</span></video></p>'
  end

  def wait_until(seconds = 10)
    Timeout.timeout(seconds) { sleep(0.1) until yield }
  end

  def wait_for_content_editor
    wait_until { page.evaluate_script(<<~JS) }
      (function () {
        var editor = window.tinymce && tinymce.get('post_content');
        return !!(editor && editor.initialized);
      })()
    JS
  end

  def open_editor
    admin_sign_in
    visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/posts/new"
    wait_for_content_editor
  end

  # Creates the content editor again with the settings that a page gives.
  def start_editor_again(settings)
    page.execute_script(<<~JS)
      tinymce.get('post_content').remove();
      tinymce.init(cama_get_tinymce_settings($.extend({ selector: '#post_content' }, #{settings.to_json})));
    JS
    wait_for_content_editor
  end

  def round_trip(html)
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent(#{html.to_json});
        return editor.getContent();
      })()
    JS
  end

  it 'returns the content of a video element as written' do
    open_editor

    expect(round_trip("<p>a</p><video controls>#{media_content}</video>"))
      .to eq("<p>a</p>\n<p><video controls=\"controls\" width=\"300\" height=\"150\">#{media_content}</video></p>")
  end

  it 'returns the content of an audio, an iframe and an object element as written' do
    open_editor

    expect(round_trip("<p>a</p><audio controls>#{media_content}</audio>"))
      .to eq("<p>a</p>\n<p><audio controls=\"controls\">#{media_content}</audio></p>")
    expect(round_trip("<p>a</p><iframe src=\"about:blank\">#{media_content}</iframe>"))
      .to eq("<p>a</p>\n<p><iframe src=\"about:blank\">#{media_content}</iframe></p>")
    expect(round_trip("<p>a</p><object data=\"a.swf\">#{media_content}</object>"))
      .to eq("<p>a</p>\n<p><object data=\"a.swf\" width=\"300\" height=\"150\">#{media_content}</object></p>")
  end

  # The media plugin shows a placeholder for a media element, and keeps its content in an attribute
  # of the placeholder. The document of the editor thus runs no script and no on* attribute of the
  # content.
  it 'runs no script and no on* attribute of media content in the document of the editor' do
    open_editor

    round_trip("<p>a</p><video controls>#{media_content}</video>" \
               "<iframe src=\"about:blank\">#{media_content}</iframe>")
    sleep 1
    result = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        return [window.camaMediaRan === undefined, editor.getWin().camaMediaRan === undefined,
                editor.getBody().querySelectorAll('script, source, span[style]').length,
                editor.getBody().querySelectorAll('[data-mce-html]').length];
      })()
    JS
    expect(result).to eq([true, true, 0, 2])
  end

  # The Preview command writes the content of the editor into a frame with sandbox="allow-scripts".
  it 'runs a script of media content in the Preview' do
    open_editor

    page.execute_script(<<~JS)
      window.camaPreviewRan = [];
      window.addEventListener('message', function (event) {
        if (event.data === 'cama-preview-ran') { window.camaPreviewRan.push(event.data); }
      });
      var editor = tinymce.get('post_content');
      editor.setContent('<p>a</p><video controls><script>parent.postMessage("cama-preview-ran", "*");</script></video>');
      editor.execCommand('mcePreview');
    JS
    wait_until { page.evaluate_script('window.camaPreviewRan.length').positive? }
    expect(page.evaluate_script('window.camaPreviewRan')).to eq(['cama-preview-ran'])
  end

  # A resize of the placeholder and an OK in the media dialog write the content of the media
  # element again. The HTML parser and the writer of the media plugin write that content. A browser
  # ends a p element before a block in a video element. So the editor of a trusted role puts no p
  # element around that video element.
  it 'writes the content of a media element again after a resize or an OK in the media dialog' do
    open_editor
    round_trip('<p>a</p><video controls><source src="a.mp4"><P></P></video>')

    expect(page.evaluate_script(<<~JS))
      (function () {
        var editor = tinymce.get('post_content');
        var placeholder = editor.getBody().querySelector('[data-mce-object]');
        editor.fire('ObjectResized', { target: placeholder, width: 300, height: 150 });
        return editor.getContent();
      })()
    JS
      .to eq("<p>a</p>\n<video controls=\"controls\" width=\"300\" height=\"150\">" \
             '<source src="a.mp4" /><p></p></video>')

    round_trip('<p>a</p><video controls><source src="a.mp4"><P></P></video>')
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.selection.select(editor.getBody().querySelector('[data-mce-object]'));
      editor.execCommand('mceMedia');
      editor.windowManager.getWindows()[0].submit();
    JS
    wait_until { !page.evaluate_script("tinymce.get('post_content').getContent()").include?('<P>') }
    expect(page.evaluate_script("tinymce.get('post_content').getContent()"))
      .to eq("<p>a</p>\n<video controls=\"controls\" width=\"300\" height=\"150\">" \
             '<source src="a.mp4" type="video/mp4" /><p></p></video>')
  end

  it 'keeps a media_filter_html value that a page gives' do
    open_editor
    start_editor_again(media_filter_html: true)

    expect(round_trip("<p>a</p><video controls>#{media_content}</video>")).to eq(filtered_video)
  end

  # A theme or a plugin turns the filter on for the editors of Camaleon with a settings handler. Its
  # script adds the handler before the post editor starts. Here, a script that Chrome runs in each
  # new document adds the handler when the document is parsed, before the ready handlers of jQuery.
  it 'turns the filter on with a settings handler that changes the defaults' do
    admin_sign_in
    browser = page.driver.browser
    script = browser.execute_cdp('Page.addScriptToEvaluateOnNewDocument', source: <<~JS)
      document.addEventListener('DOMContentLoaded', function () {
        if (!window.tinymce_global_settings) return;
        tinymce_global_settings["settings"].push(function (settings, def) {
          def.media_filter_html = true;
        });
      });
    JS
    begin
      visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/posts/new"
      wait_for_content_editor
    ensure
      browser.execute_cdp('Page.removeScriptToEvaluateOnNewDocument', identifier: script['identifier'])
    end

    expect(round_trip("<p>a</p><video controls>#{media_content}</video>")).to eq(filtered_video)
  end
end
