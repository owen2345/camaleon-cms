# frozen_string_literal: true

# TinyMCE reads an end tag only with a ">" directly after its name. A browser also reads an end tag
# with white space, a "/" or an attribute after the name, such as </i >. It ends an element there, or
# it ignores the tag. Beside other text, the text editor of a trusted role stored such a tag as text.
#
# The editor runs in the browser, so a request spec cannot show this.
RSpec.describe 'The text editor of a trusted role reads an end tag with white space as a browser', :js do
  include_context 'with the content editor of a post'

  # What the editor returns for the markup that a browser makes of the given markup.
  def through_a_browser(markup)
    through_the_editor(page.evaluate_script(<<~JS, markup))
      (function (markup) {
        var holder = document.implementation.createHTMLDocument('').createElement('div');
        holder.innerHTML = markup;
        return holder.innerHTML;
      })(arguments[0])
    JS
  end

  # The content after a script puts the markup in at the end of the content.
  def insert_at_end(content, markup)
    page.evaluate_script(<<~JS, content, markup)
      (function (content, markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(content);
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.insertContent(markup);
        return editor.getContent();
      })(arguments[0], arguments[1])
    JS
  end

  # The content after a paste event with the markup at the end of the content.
  def paste_at_end(content, markup)
    page.execute_script(<<~JS, content, markup)
      var editor = tinymce.get('post_content');
      editor.setContent(arguments[0]);
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      var clipboard = new DataTransfer();
      clipboard.setData('text/html', arguments[1]);
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
    JS
    page.evaluate_async_script('setTimeout(arguments[0], 20)')
    page.evaluate_script("tinymce.get('post_content').getContent()")
  end

  it 'stores no end tag with white space, a "/" or an attribute as text beside other text' do
    open_editor_as

    {
      '<p>a</i >c</p>' => '<p>ac</p>',
      "<p>a</i\n>c</p>" => '<p>ac</p>',
      '<p>a</i/>c</p>' => '<p>ac</p>',
      '<p>a</i title=">">c</p>' => '<p>ac</p>',
      '<p>a<b>b</b ></p>' => '<p>a<strong>b</strong></p>',
      '<p>a<b>b</B >' => '<p>a<strong>b</strong></p>',
      '<p>a</i >c<b' => '<p>ac</p>'
    }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored), markup
      expect(through_a_browser(markup)).to eq(stored), markup
      expect(through_the_editor(stored)).to eq(stored), markup
    end
  end

  it 'ends an element at such an end tag, and ignores the tag when no element of its name is open' do
    open_editor_as

    expect(through_the_editor('<p>a<b>b</b >c</p>')).to eq('<p>a<strong>b</strong>c</p>')
    expect(through_the_editor('<p>a</p></i ><p>c</p>')).to eq("<p>a</p>\n<p>c</p>")
    expect(through_the_editor('<b><object>x</b >y</object></b>'))
      .to eq(through_a_browser('<b><object>x</b >y</object></b>'))
  end

  it 'reads such an end tag in an insert and in a paste' do
    open_editor_as

    expect(insert_at_end('<p>written</p>', 'a</i >c')).to eq('<p>writtenac</p>')
    # The paste plugin of TinyMCE pastes markup with no other tag than p, div, br and span as text.
    expect(paste_at_end('<p>written</p>', '<p>a</i >c <em>d</em></p>'))
      .to eq("<p>written</p>\n<p>ac <em>d</em></p>")
  end

  it 'keeps the text of such a tag where a browser reads text' do
    open_editor_as

    [
      '<p>a&lt;/i &gt;c</p>',
      '<p>a<!-- </i > -->c</p>',
      '<p title="&lt;/i &gt;">ac</p>',
      '<p>a<script>"</i >"</script>c</p>',
      '<p>a<textarea>x&lt;/i &gt;y</textarea>c</p>',
      '<p>a<svg><![CDATA[</i >]]></svg>c</p>'
    ].each { |markup| expect(through_the_editor(markup)).to eq(markup) }
    expect(through_the_editor('<p>a<textarea>x</i >y</textarea >c</p>'))
      .to eq('<p>a<textarea>x&lt;/i &gt;y</textarea>c</p>')
    expect(through_the_editor('<p>a<noscript>x</i >y</noscript >c</p>'))
      .to eq('<p>a<noscript>x</i >y</noscript>c</p>')
  end

  it 'keeps the rules of TinyMCE for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</i >c</p>')).to eq('<p>a&lt;/i &gt;c</p>')
  end
end
