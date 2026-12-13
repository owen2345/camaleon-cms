# frozen_string_literal: true

# A browser ignores one line feed directly after the start tag of a pre, textarea or listing
# element. TinyMCE wrote the text of such an element as its document holds it. So a save in a text
# editor removed one line feed from the start of that text, and an empty first line went from the
# page. The setup of Camaleon now writes one more line feed there. The editor runs in the browser,
# so a request spec cannot show this.
RSpec.describe 'A line feed at the start of a pre element in the text editor of a post', :js do
  let(:site) { CamaleonCms::Site.first }
  let(:post_type_id) { site.post_types.where(slug: :post).pick(:id) }
  let(:role) { site.user_roles.create!(name: 'Writer', slug: 'line_feed_writer') }
  let(:writer) { create(:user, role: role.slug, site: site) }

  def wait_until(seconds = 10)
    Timeout.timeout(seconds) { sleep(0.1) until yield }
  end

  def open_editor_as(username = 'admin', password = 'admin123')
    admin_sign_in(username, password)
    visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/posts/new"
    wait_until do
      page.evaluate_script(<<~JS)
        (function () {
          var editor = window.tinymce && tinymce.get('post_content');
          return !!(editor && editor.initialized);
        })()
      JS
    end
  end

  def open_editor_as_writer
    role.set_meta("_post_type_#{site.id}", %w[edit create].index_with { [post_type_id] })
    open_editor_as(writer.username, '12345678')
  end

  # The content that the editor returns after it gets the markup: what a save stores.
  def through_the_editor(content)
    page.evaluate_script(<<~JS, content)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return editor.getContent();
      })(arguments[0])
    JS
  end

  # The text that a browser shows for the first pre element of the markup.
  def text_in_a_browser(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var other = document.implementation.createHTMLDocument('');
        other.body.innerHTML = markup;
        return other.body.querySelector('pre').textContent;
      })(arguments[0])
    JS
  end

  it 'keeps an empty first line of a pre element, also after a second save' do
    open_editor_as
    content = "<pre>\n\nabc</pre>"
    stored = through_the_editor(content)

    expect(stored).to eq(content)
    expect(through_the_editor(stored)).to eq(content)
    expect(through_the_editor("<pre>\n\n\n  abc\ndef</pre>")).to eq("<pre>\n\n\n  abc\ndef</pre>")
  end

  it 'keeps that line for a role with no permission for markup that can run' do
    open_editor_as_writer
    content = "<pre>\n\nabc</pre>"
    stored = through_the_editor(content)

    expect(stored).to eq(content)
    expect(through_the_editor(stored)).to eq(content)
  end

  # A browser ignores one line feed there, so the element shows the same text without it. The
  # editor of a trusted role keeps that line feed (the next example).
  it 'removes one line feed after the start tag for another role, and the page shows the same text' do
    open_editor_as_writer
    stored = through_the_editor("<pre>\nabc</pre>")

    expect(stored).to eq('<pre>abc</pre>')
    expect(text_in_a_browser(stored)).to eq(text_in_a_browser("<pre>\nabc</pre>"))
  end

  # The document of the editor does not hold that line feed. The editor of a trusted role marks the
  # element when it reads the markup, and writes the line feed again at a save.
  it 'keeps one line feed after the start tag for a trusted role, also after a second save' do
    open_editor_as

    ["<pre>\nabc</pre>", "<pre>\n<strong>x</strong></pre>", "<p><textarea>\nabc</textarea></p>",
     "<pre class=\"c\">\n  a\nb</pre>", '<pre>abc</pre>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  it 'keeps two line feeds at the start of a textarea element' do
    open_editor_as

    expect(through_the_editor("<p><textarea>\n\nabc</textarea></p>")).to eq("<p><textarea>\n\nabc</textarea></p>")
  end

  # A paste event with the markup, after the content of the editor.
  def paste_after_content(markup)
    page.evaluate_async_script(<<~JS, markup)
      var done = arguments[1], editor = tinymce.get('post_content');
      editor.setContent('<p>written</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      var clipboard = new DataTransfer();
      clipboard.setData('text/html', arguments[0]);
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      setTimeout(function () { done(editor.getContent()); }, 100);
    JS
  end

  # With such a listener, the paste plugin puts the paste into a document of its own, and reads the
  # markup back. That document does not hold the line feed that a browser ignores.
  it 'keeps an empty first line of a pasted pre element when a page has a PastePostProcess listener' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")

    expect(paste_after_content("<pre>\n\nabc</pre>")).to include("<pre>\n\nabc</pre>")
    expect(paste_after_content("<pre>\n\nabc</pre>")).to include("<pre>\n\nabc</pre>")
  end

  # The paste listener of Camaleon writes one more line feed after such a start tag in the text of
  # the paste. The markup that the paste plugin reads back then holds the line feed of the paste.
  it 'keeps one line feed after the start tag of a pasted pre element with such a listener' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")

    expect(paste_after_content("<pre>\nabc</pre>")).to include("<pre>\nabc</pre>")
    expect(paste_after_content("<p><textarea class=\"a\">\nabc</textarea></p>"))
      .to include("<textarea class=\"a\">\nabc</textarea>")
    expect(paste_after_content('<pre>abc</pre>')).to include('<pre>abc</pre>')
  end

  it 'keeps that line of a pasted pre element with no such listener' do
    open_editor_as

    expect(paste_after_content("<pre>\n\nabc</pre>")).to include("<pre>\n\nabc</pre>")
  end

  it 'adds no line feed when the text of the pre element starts with another character' do
    open_editor_as

    expect(through_the_editor("<pre>abc\n\ndef</pre>")).to eq("<pre>abc\n\ndef</pre>")
    expect(through_the_editor("<pre><strong>\nx</strong></pre>")).to eq("<pre><strong>\nx</strong></pre>")
  end
end
