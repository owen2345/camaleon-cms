# frozen_string_literal: true

# A browser reads "<![CDATA[x]]>" as a comment in an element of HTML, and a page does not show it. In an
# element of SVG or MathML, a browser reads the same markup as a CDATA section, and a page shows its text.
# TinyMCE wrote each comment that starts with "[CDATA[" as a CDATA section. So the text editor of a trusted
# role stored hidden text in a form that a page shows. That editor now stores such a comment as a section
# only where a browser reads the section as the same comment.
#
# The editor runs in the browser, so a request spec cannot show this.
RSpec.describe 'A comment that starts with "[CDATA[" in a text editor', :js do
  include_context 'with the content editor of a post'

  # Pastes the markup after "written" with a paste event. Returns the items that the dialog box lists. The
  # choice is the button to click in that dialog box: "remove" or "keep". A script clicks it, because a click
  # of the mouse can miss the button while the dialog box opens.
  def paste(markup, choice)
    page.execute_script(<<~JS, markup)
      var editor = tinymce.get('post_content');
      editor.setContent('<p>written</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      var clipboard = new DataTransfer();
      clipboard.setData('text/html', arguments[0]);
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
    JS
    wait_until { page.evaluate_script("!!document.querySelector('.mce-window .mce-cama-paste-#{choice} button')") }
    items = page.evaluate_script(<<~JS)
      [].map.call(document.querySelectorAll('.mce-window .cama-paste-item'), function (item) { return item.textContent; })
    JS
    page.execute_script("document.querySelector('.mce-window .mce-cama-paste-#{choice} button').click()")
    wait_until { !page.evaluate_script("!!document.querySelector('.mce-window')") }
    page.evaluate_async_script('setTimeout(arguments[0], 20)')
    items
  end

  def content
    page.evaluate_script("tinymce.get('post_content').getContent()")
  end

  # Inserts the markup at the end of a paragraph with the text "w", as a script of a page does. Then it
  # inserts "X" at the caret.
  def insert_markup(markup)
    page.execute_script(<<~JS, markup)
      var editor = tinymce.get('post_content');
      editor.setContent('<p>w</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      editor.insertContent(arguments[0]);
      editor.insertContent('X');
    JS
  end

  # Inserts the markup at a caret after the first character of the text of an element of the content.
  def insert_at_caret(written, element, markup)
    page.execute_script(<<~JS, written, element, markup)
      var editor = tinymce.get('post_content');
      editor.setContent(arguments[0]);
      editor.selection.setCursorLocation(editor.getBody().querySelector(arguments[1]).firstChild, 1);
      editor.insertContent(arguments[2]);
    JS
  end

  # The text that a page shows for the markup. A document with no window reads the markup, as a browser does.
  def shown_text(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var holder = document.implementation.createHTMLDocument('').createElement('div');
        holder.innerHTML = markup;
        return holder.textContent;
      })(arguments[0])
    JS
  end

  # TinyMCE removes a formatting element that holds only a CDATA section. In an element of SVG or MathML
  # that holds HTML, such as foreignObject, a browser then reads the section as text.
  it 'keeps a formatting element that holds only a CDATA section, in an element of svg that holds HTML' do
    open_editor_as

    { '<svg><foreignObject><b><![CDATA[secret]]></b></foreignObject></svg>' =>
        '<p><svg><foreignobject><strong><![CDATA[secret]]></strong></foreignobject></svg></p>',
      '<svg><foreignObject><sub><![CDATA[secret]]></sub></foreignObject></svg>' =>
        '<p><svg><foreignobject><sub><![CDATA[secret]]></sub></foreignobject></svg></p>',
      '<svg><desc><em><![CDATA[secret]]></em></desc></svg>' =>
        '<p><svg><desc><em><![CDATA[secret]]></em></desc></svg></p>',
      '<math><mi><sup><![CDATA[secret]]></sup></mi></math>' =>
        '<p><math><mi><sup><![CDATA[secret]]></sup></mi></math></p>' }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
      expect(shown_text(stored)).to eq('')
    end
  end

  # In an element of HTML, a browser reads a section with no end as a comment up to the end of the content.
  # The editor stores that comment with its end. Before, the first save stored a section, and the second
  # save removed the strong element.
  it 'keeps a formatting element that holds only a CDATA section with no end' do
    open_editor_as
    stored = '<p><svg><foreignobject><strong><!--[CDATA[secret--></strong></foreignobject></svg></p>'

    expect(through_the_editor('<svg><foreignObject><b><![CDATA[secret')).to eq(stored)
    expect(through_the_editor(stored)).to eq(stored)
  end

  # In an element of SVG or MathML, a browser reads a CDATA section as text. So a comment there stays a
  # comment.
  it 'stores a comment in an element of svg or MathML as a comment' do
    open_editor_as

    ['<svg><text><!--[CDATA[secret]]--></text></svg>',
     '<svg><foreignobject><!--[CDATA[secret]]--></foreignobject></svg>',
     '<math><mtext><!--[CDATA[secret]]--></mtext></math>'].each do |markup|
      expect(through_the_editor(markup)).to eq("<p>#{markup}</p>")
      expect(shown_text(through_the_editor("<p>#{markup}</p>"))).to eq('')
    end
  end

  # In an element of HTML, a browser ends a CDATA section at the first ">". So a comment with a ">" in its
  # text stays a comment there.
  it 'stores a comment with a ">" in its text as a comment' do
    open_editor_as

    ['<p><!--[CDATA[a>b]]--></p>',
     '<p><svg><foreignobject><strong><!--[CDATA[a>b]]--></strong></foreignobject></svg></p>'].each do |markup|
      expect(through_the_editor(markup)).to eq(markup)
      expect(shown_text(markup)).to eq('')
    end
  end

  # A section of HTML ends with "]]>", so a browser reads "]]" at the end of its comment. A comment with no
  # "]]" at its end thus stays a comment. Before, the editor stored a section, and the comment got "]]".
  it 'stores a comment with no "]]" at its end as a comment' do
    open_editor_as

    ['<p>a<!--[CDATA[x-->b</p>', '<p>a<!--[CDATA[x]]y-->b</p>',
     '<p><strong><!--[CDATA[x--></strong></p>'].each do |markup|
      expect(through_the_editor(markup)).to eq(markup)
    end
    expect(through_the_editor('<p>a<!--[CDATA[x]]]]-->b</p>')).to eq('<p>a<![CDATA[x]]]]>b</p>')
  end

  # A browser reads these sections as the author wrote them. It reads text in an element of SVG, and a comment
  # in an element of HTML. A comment of HTML with no ">" in its text gets the form of a section, as before.
  it 'keeps a CDATA section where a browser reads it as written' do
    open_editor_as

    { '<svg><text><![CDATA[shown<b>]]></text></svg>' => '<p><svg><text><![CDATA[shown<b>]]></text></svg></p>',
      '<p>a<![CDATA[x]]></p>' => '<p>a<![CDATA[x]]></p>',
      '<p>a<!--[CDATA[x]]--></p>' => '<p>a<![CDATA[x]]></p>' }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
      expect(shown_text(stored)).to eq(shown_text(markup))
    end
  end

  # TinyMCE parses the markup of an insert two times. A section of svg stays a section at the second parse.
  it 'applies the rule to an insert' do
    open_editor_as

    { '<svg><foreignObject><b><![CDATA[secret]]></b></foreignObject></svg>' =>
        '<p>w<svg><foreignobject><strong><![CDATA[secret]]></strong></foreignobject></svg>X</p>',
      '<svg><text><![CDATA[a>b<i>]]></text></svg>' => '<p>w<svg><text><![CDATA[a>b<i>]]></text></svg>X</p>',
      '<svg><text><!--[CDATA[secret]]--></text></svg>' =>
        '<p>w<svg><text><!--[CDATA[secret]]--></text></svg>X</p>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # The markup of an insert goes into the element at the caret. In an element of svg or MathML, a browser
  # reads a CDATA section as text, also in an a element there. Before, the editor read each section of an
  # insert as a section of HTML, and stored a comment that hid the text.
  it 'keeps a section that goes in at a caret in an svg or math element' do
    open_editor_as

    { ['<svg><text>ab</text></svg>', 'text', '<![CDATA[x]]>'] => '<p><svg><text>a<![CDATA[x]]>b</text></svg></p>',
      ['<svg><text>ab</text></svg>', 'text', '<a href="#"><![CDATA[x]]></a>'] =>
        '<p><svg><text>a<a href="#"><![CDATA[x]]></a>b</text></svg></p>',
      ['<math><mi>ab</mi></math>', 'mi', '<![CDATA[x]]>'] => '<p><math><mi>a<![CDATA[x]]>b</mi></math></p>',
      ['<svg><foreignObject>ab</foreignObject></svg>', 'foreignObject', '<![CDATA[x]]>'] =>
        '<p><svg><foreignobject>a<![CDATA[x]]>b</foreignobject></svg></p>' }.each do |(written, element, markup), kept|
      insert_at_caret(written, element, markup)
      expect(content).to eq(kept)
      expect(shown_text(kept)).to eq('axb')
    end
  end

  # In an element of HTML at the caret, and in a b element of the insert, a browser reads a comment. The rule
  # for a comment applies there, and the page shows no text of the section. In a text element of svg, the b
  # element becomes a tspan element. There, a browser reads a section as text, so the comment stays a comment.
  it 'keeps a section hidden that goes in at a caret where a browser reads a comment' do
    open_editor_as

    { ['<svg><foreignObject>ab</foreignObject></svg>', 'foreignObject', '<b><![CDATA[x]]></b>'] =>
        '<p><svg><foreignobject>a<strong><![CDATA[x]]></strong>b</foreignobject></svg></p>',
      ['<svg><foreignObject><i>ab</i></foreignObject></svg>', 'i', '<![CDATA[x]]>'] =>
        '<p><svg><foreignobject><i>a<![CDATA[x]]>b</i></foreignobject></svg></p>',
      ['<svg><text>ab</text></svg>', 'text', '<b><![CDATA[x]]></b>'] =>
        '<p><svg><text>a<tspan font-weight="bold"><!--[CDATA[x]]--></tspan>b</text></svg></p>' }
      .each do |(written, element, markup), stored|
      insert_at_caret(written, element, markup)
      expect(content).to eq(stored)
      expect(shown_text(stored)).to eq('ab')
    end
  end

  # TinyMCE reads a comment start with no end as text. An added comment end after it ended the comment of the
  # author for a browser. Before, a section after such a start got that end, and the page hid the text
  # between the two.
  it 'leaves a section after a comment start with no end as written' do
    open_editor_as

    { '<p>a<!--> b <![CDATA[x]]></p><p>c</p>' => "<p>a&lt;!--&gt; b <![CDATA[x]]></p>\n<p>c</p>",
      '<p>a</p><!-- y <![CDATA[x]]> secret' =>
        "<p>a</p>\n<p>&lt;!-- y</p>\n<![CDATA[x]]>\n<p>secret</p>" }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
    end
  end

  # The dialog box lists each such comment in the form that a save gives it.
  it 'applies the rule to a paste, and lists the comment in its stored form' do
    open_editor_as

    items = paste('<svg><foreignObject><b><![CDATA[secret]]></b></foreignObject></svg>', :keep)
    expect(items).to eq(['<![CDATA[secret]]>'])
    expect(content).to eq('<p>written<svg><foreignobject><strong><![CDATA[secret]]></strong></foreignobject></svg></p>')

    items = paste('<svg><text><!--[CDATA[secret]]--></text></svg>', :keep)
    expect(items).to eq(['<!--[CDATA[secret]]-->'])
    expect(content).to eq('<p>written<svg><text><!--[CDATA[secret]]--></text></svg></p>')

    items = paste('<svg><text><![CDATA[a>b<i>]]></text></svg>', :keep)
    expect(items).to eq(['<![CDATA[a>b<i>]]>'])
    expect(content).to eq('<p>written<svg><text><![CDATA[a>b<i>]]></text></svg></p>')
  end

  # The strong element then holds nothing, and TinyMCE removes it.
  it 'removes the comment from a paste with the default choice' do
    open_editor_as

    paste('<svg><foreignObject><b><![CDATA[secret]]></b></foreignObject></svg>', :remove)
    expect(content).to eq('<p>written<svg><foreignobject></foreignobject></svg></p>')
  end

  # An author can remove the strong element in the editor. The comment is then directly in the foreignObject
  # element, where a browser reads a CDATA section as text.
  it 'stores a comment that an author moves into an element of svg as a comment' do
    open_editor_as

    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<svg><foreignObject><b>k<![CDATA[secret]]></b></foreignObject></svg>');
      var strong = editor.getBody().querySelector('strong');
      strong.removeChild(strong.firstChild);
      strong.parentNode.replaceChild(strong.firstChild, strong);
    JS
    expect(content).to eq('<p><svg><foreignobject><!--[CDATA[secret]]--></foreignobject></svg></p>')
  end

  # TinyMCE reads the content of a title element of svg as one text, so its serializer reads no comment there.
  # Content that goes in at a caret in such an element puts a comment with a mark of the editor into that
  # text. Before, a save stored the mark.
  it 'stores no mark of the editor for content that goes in at a caret in an element with raw text of svg' do
    open_editor_as

    { '<!--[CDATA[y]]-->' => '<p><svg><title>a<!--[CDATA[y]]-->b</title></svg></p>',
      '<![CDATA[x]]>' => '<p><svg><title>a<![CDATA[x]]>b</title></svg></p>',
      '<![CDATA[a>b]]>' => '<p><svg><title>a<![CDATA[a>b]]>b</title></svg></p>' }.each do |markup, stored|
      page.execute_script(<<~JS, markup)
        var editor = tinymce.get('post_content');
        editor.setContent('<svg><title>ab</title></svg>');
        editor.selection.setCursorLocation(editor.getBody().querySelector('title').firstChild, 1);
        editor.selection.setContent(arguments[0]);
      JS
      expect(content).to eq(stored)
    end
  end

  # TinyMCE can read the markup after a processing instruction into that instruction. Before, a comment with
  # a mark of the editor in that markup kept its mark at a save.
  it 'stores no mark of the editor in the value of a processing instruction' do
    open_editor_as

    expect(through_the_editor('<p>a <?=$x?><!--[CDATA[y]]--><?=$z?> b</p>'))
      .to eq('<p>a <!--?=$x? &gt;&lt;!--[CDATA[y]]--&gt;&lt;?=$z?--> b</p>')
    expect(through_the_editor('<p>a <?=$x?><![CDATA[y]]><?=$z?> b</p>'))
      .to eq('<p>a <!--?=$x? &gt;&lt;![CDATA[y]]&gt;&lt;?=$z?--> b</p>')
  end

  # TinyMCE reads "<g<textarea>" as the text "<g" and a textarea start tag. The step that adds the marks
  # reads one tag there. So a mark went into the text of the textarea element, and a save stored it. A
  # section in that text also became a comment.
  it 'stores no mark of the editor in the text of a textarea element' do
    open_editor_as

    { '<g<textarea><![CDATA[x]]>' => '<p>a&lt;g<textarea>&lt;![CDATA[x]]&gt;</textarea>b</p>',
      '<g<textarea><!--[CDATA[x]]-->' => '<p>a&lt;g<textarea>&lt;!--[CDATA[x]]--&gt;</textarea>b</p>',
      '<g<style><![CDATA[x]]>' => '<p>a&lt;g<style><![CDATA[x]]></style>b</p>' }.each do |markup, stored|
      insert_at_caret('<p>ab</p>', 'p', markup)
      expect(content).to eq(stored)

      page.execute_script(<<~JS, markup)
        var editor = tinymce.get('post_content');
        editor.setContent('<p>ab</p>');
        editor.selection.setCursorLocation(editor.getBody().querySelector('p').firstChild, 1);
        editor.selection.setContent(arguments[0]);
      JS
      expect(content).to eq(stored)
    end
  end

  # TinyMCE removes the svg element of that role, and writes each such comment as a section.
  it 'keeps the rules of TinyMCE for a role that is not trusted' do
    open_editor_as_writer

    { '<p><b><![CDATA[x]]></b></p>' => '<p><![CDATA[x]]></p>',
      '<p><!--[CDATA[a>b]]--></p>' => '<p><![CDATA[a>b]]></p>',
      '<svg><text><![CDATA[x]]></text></svg>' => '<![CDATA[x]]>',
      '<svg><text><!--[CDATA[x]]--></text></svg>' => '<![CDATA[x]]>',
      '<svg><foreignObject><b><![CDATA[x]]></b></foreignObject></svg>' => '<![CDATA[x]]>' }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
    end
  end
end
