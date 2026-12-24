# frozen_string_literal: true

# TinyMCE reads some character references in another way than a browser. It reads a name with no
# ";", such as "&amp" before a space, as text. It reads all letters and digits after "&#" as one
# number. So a save in a text editor stored another value than the one that the page showed. The
# setup of Camaleon writes such a reference again before TinyMCE reads the content.
RSpec.describe 'Character references in the text editor of a post', :js do
  let(:post_type_id) { CamaleonCms::Site.first.post_types.where(slug: :post).pick(:id) }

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
  def start_editor_again(settings_js)
    page.execute_script(<<~JS)
      tinymce.get('post_content').remove();
      var settings = cama_get_tinymce_settings({ selector: '#post_content' });
      #{settings_js}
      tinymce.init(settings);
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

  # Puts the caret after the "a" of a paragraph, and inserts the markup there as a command does.
  def insert_in_paragraph(html)
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>abc</p>');
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        editor.insertContent(#{html.to_json});
        return editor.getContent();
      })()
    JS
  end

  # Pastes the markup at the end of the content with the paste command, as a plugin does.
  def paste_command(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>written</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: markup });
        return editor.getContent();
      })(arguments[0])
    JS
  end

  before { open_editor }

  # A browser reads "&amp" and "&nbsp" before a space as "&" and a no-break space. TinyMCE stored
  # "&amp;amp" and "&amp;nbsp", so the page then showed the names as text.
  it 'keeps an attribute value with a name that has no ";"' do
    expect(round_trip('<p title="Tom &amp Jerry &nbsp x">t</p>'))
      .to eq('<p title="Tom &amp; Jerry &nbsp; x">t</p>')
  end

  # A browser reads "&reg" before "#" as the registered sign.
  it 'keeps the address of a link with such a name' do
    expect(round_trip('<p><a href="?a=1&reg#top">l</a></p>')).to eq('<p><a href="?a=1&reg;#top">l</a></p>')
  end

  # A browser reads "&copy" before "=" in an attribute value as text, and TinyMCE does too.
  it 'keeps a query string with such a name before "="' do
    expect(round_trip('<p><a href="/p?a=1&copy=2">l</a></p>')).to eq('<p><a href="/p?a=1&amp;copy=2">l</a></p>')
  end

  it 'keeps the text of an element with such names' do
    expect(round_trip('<p>a &lt b &copy c &amp d</p>')).to eq('<p>a &lt; b &copy; c &amp; d</p>')
  end

  # TinyMCE reads "&#8217s" as the character alone, so the "s" was lost.
  it 'keeps the letters after the number of a numeric reference' do
    expect(round_trip('<p title="it&#8217s">it&#8217s</p>')).to eq('<p title="it&rsquo;s">it&rsquo;s</p>')
  end

  # A browser reads "&#106q;" as "jq;". TinyMCE reads "j", which made the script scheme.
  it 'makes no script URL from "&#106q;" at the start of a URL value' do
    expect(round_trip('<p><a href="&#106q;avascript:void(0)">l</a></p>'))
      .to eq('<p><a href="jq;avascript:void(0)">l</a></p>')
  end

  # A browser keeps "&ltp;" in an attribute value as written. TinyMCE reads "<p;".
  it 'makes no "<" from "&ltp;" in an attribute value' do
    expect(round_trip('<p title="&ltp; a">t</p>')).to eq('<p title="&amp;ltp; a">t</p>')
  end

  # A browser reads U+FFFD for such a number. TinyMCE makes two other characters from it.
  it 'reads a reference to a number above U+10FFFF as U+FFFD' do
    expect(round_trip('<p title="a&#10659840;b">t</p>')).to eq(%(<p title="a#{0xFFFD.chr(Encoding::UTF_8)}b">t</p>))
  end

  # A browser reads U+FFFD for the number 0. TinyMCE reads U+0000, which the document of the
  # editor drops in the text of a paragraph.
  it 'reads a reference to the number 0 as U+FFFD' do
    replacement = 0xFFFD.chr(Encoding::UTF_8)

    expect(round_trip('<p title="R&amp;D &#0; x">a&#0;b</p>'))
      .to eq(%(<p title="R&amp;D #{replacement} x">a#{replacement}b</p>))
  end

  # A text can hold the character U+0000 itself. The parts before and after it are no reference
  # together. The document of the editor drops that character in the text of a paragraph.
  it 'makes no reference from the two parts of a text around U+0000' do
    expect(round_trip("<p>&am#{0.chr}p; x &amp y</p>")).to eq('<p>&amp;amp; x &amp; y</p>')
  end

  # A browser reads U+0000 in the text of an SVG text element as U+FFFD.
  it 'keeps U+0000 in a text that it writes again' do
    start_editor_again("settings.valid_elements = '*[*]';")

    expect(round_trip("<svg><text>a#{0.chr}b &amp c</text></svg>"))
      .to eq(%(<p><svg><text>a#{0xFFFD.chr(Encoding::UTF_8)}b &amp; c</text></svg></p>))
  end

  # A browser and TinyMCE read "&#13;" as a carriage return. TinyMCE writes that character to the
  # document of the editor, which reads it as a line feed. The editor does not write such content
  # again. The text of a pre element keeps its line ends.
  # - The editor of a trusted role runs the parser of TinyMCE two times of its own. It compares the
  #   elements of the content with the elements that a browser reads in it.
  it 'stores a line feed for "&#13;", and does not write the content again (a limit of TinyMCE)' do
    content, parsers = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), parser = tinymce.html.SaxParser, parsers = 0;
        tinymce.html.SaxParser = function (callbacks, schema) { parsers++; return parser(callbacks, schema); };
        editor.setContent('<p title="a&#13;b">t</p><pre>c&#13;d</pre>');
        tinymce.html.SaxParser = parser;
        return [editor.getContent(), parsers];
      })()
    JS

    expect(content).to eq(%(<p title="a\nb">t</p>\n<pre>c\nd</pre>))
    expect(parsers).to eq(2)
  end

  # The parser of TinyMCE reads an end tag or a comment that the content ends inside of as that
  # tag or comment. The content from there on stays as written.
  it 'keeps a tag or a comment that the content ends inside of' do
    expect(round_trip('<p>x &amp y</p')).to eq('<p>x &amp; y</p>')
    expect(round_trip('<p title="Tom &amp Jerry">t</p>x &amp y<!-- c --'))
      .to eq(%(<p title="Tom &amp; Jerry">t</p>\n<p>x &amp; y</p>\n<!-- c -->))
  end

  it 'keeps such a value in single quotes and with no quotes' do
    expect(round_trip("<p title='a &amp b' lang=x&amp>t</p>")).to eq('<p title="a &amp; b" lang="x&amp;">t</p>')
  end

  it 'keeps such a value in markup that a command inserts in a paragraph' do
    expect(insert_in_paragraph('<p title="Tom &amp Jerry">t</p>'))
      .to eq(%(<p>a</p>\n<p title="Tom &amp; Jerry">t</p>\n<p>bc</p>))
  end

  # TinyMCE removes the href of a tag that holds the text "data-mce-type". A browser reads that
  # text in the second title, so the changed content gave TinyMCE a tag with no href. The whole
  # content then stays as written, and TinyMCE reads "&#45type" as "-".
  it 'leaves the content as written when its change gives TinyMCE other attribute names' do
    expect(round_trip('<p title="Tom &amp Jerry"><a href="/x" title="data-mce&#45type">l</a></p>'))
      .to eq('<p title="Tom &amp;amp Jerry"><a href="/x" title="data-mce-">l</a></p>')
  end

  # TinyMCE and a browser read each of these references in the same way.
  it 'returns content with other references as written' do
    content = '<p title="caf&eacute; &amp; &lt;b&gt; &quot;q&quot;">a &amp; b&nbsp;&copy; &lt;i&gt; &rsquo;</p>'

    expect(round_trip(content)).to eq(content)
  end

  # The editor reads the content of a video element as raw text, and stores it as written.
  it 'returns the content of a video element as written' do
    content = '<p><video controls="controls" width="300" height="150">' \
              '<source src="/a.mp4?x=1&copy" type="video/mp4" /></video></p>'

    expect(round_trip(content)).to eq(content)
  end

  # The paste plugin reads a paste with a parser of its own. The paste listener of Camaleon gives
  # that parser each such reference in a form that TinyMCE and a browser read in the same way.
  it 'reads a reference of a pasted markup as a browser reads it' do
    expect(paste_command('<p title="Tom &amp Jerry">t &#8217s</p>'))
      .to eq(%(<p>written</p>\n<p title="Tom &amp; Jerry">t &rsquo;s</p>))
  end

  # The paste plugin reads markup with only p, div, span and br tags as plain text, before the paste
  # listener of Camaleon. So the first paste listener gives that markup the same form.
  it 'reads a reference of a paste event that holds only markup of p elements as a browser reads it' do
    pasted = page.evaluate_async_script(<<~JS)
      var done = arguments[0], editor = tinymce.get('post_content');
      editor.setContent('<p>one</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      var clipboard = new DataTransfer();
      clipboard.setData('text/html', '<p>x &#8217s y</p>');
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      setTimeout(function () { done(editor.getContent()); }, 100);
    JS

    expect(pasted).to eq('<p>onex &rsquo;s y</p>')
  end

  # The media plugin makes a placeholder of a pasted media element with a parser of its own.
  it 'reads a reference in the content of a pasted video element as TinyMCE does (a known limit)' do
    pasted = paste_command('<video controls="controls"><source src="/a.mp4" title="Tom &amp Jerry" /></video>')

    expect(pasted).to include('<source src="/a.mp4" title="Tom &amp;amp Jerry" />')
  end

  # An editor of a page with its own setup has no parse function of Camaleon.
  it 'reads a reference as TinyMCE does in an editor of a page that gives its own setup (a known limit)' do
    start_editor_again('settings.setup = function () {};')

    expect(round_trip('<p title="Tom &amp Jerry">t</p>')).to eq('<p title="Tom &amp;amp Jerry">t</p>')
  end
end
