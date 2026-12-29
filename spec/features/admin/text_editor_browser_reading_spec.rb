# frozen_string_literal: true

# TinyMCE reads markup with missing or wrong end tags in another way than a browser. A page shows
# "three" of <p>one <i>two</p><p>three</p> in italics, and the text editor showed and stored it as
# normal text. The editor of a trusted role now lets a browser read such markup first.
#
# The editor runs in the browser, so a request spec cannot show this.
RSpec.describe 'The text editor of a trusted role reads markup as a browser', :js do
  include_context 'with the content editor of a post'

  let(:unclosed) { '<p>one <i>two</p><p>three</p>' }
  let(:as_a_page) { "<p>one <i>two</i></p>\n<p><i>three</i></p>" }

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

  # Pastes the markup at the end of the content with a paste event. Returns the items of the dialog box,
  # and the content after the keep choice.
  def paste_and_keep(markup)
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
    items = page.evaluate_script(<<~JS)
      [].map.call(document.querySelectorAll('.mce-window .cama-paste-item'), function (item) { return item.textContent; })
    JS
    page.execute_script("document.querySelector('.mce-window .mce-cama-paste-keep button').click()")
    wait_until { !page.evaluate_script("!!document.querySelector('.mce-window')") }
    page.evaluate_async_script('setTimeout(arguments[0], 20)')
    [items, page.evaluate_script("tinymce.get('post_content').getContent()")]
  end

  # True when the editor makes an inert document for the content. TinyMCE alone stops with an error for
  # very deep markup, as before the browser reading.
  def read_by_browser?(markup)
    page.evaluate_script(<<~JS, unclosed + markup)
      (function (markup) {
        var implementation = document.implementation, made = implementation.createHTMLDocument, reads = 0;
        implementation.createHTMLDocument = function () { reads++; return made.apply(this, arguments); };
        try { tinymce.get('post_content').setContent(markup); } catch (error) { /* TinyMCE alone */ }
        finally { implementation.createHTMLDocument = made; }
        return reads > 0;
      })(arguments[0])
    JS
  end

  it 'stores an i or b element with no end tag in each later paragraph, as a page shows it' do
    open_editor_as

    expect(through_the_editor("#{unclosed}<p>four</p>")).to eq("#{as_a_page}\n<p><i>four</i></p>")
    expect(through_the_editor('<p>a <b>b</p><p>c</p>')).to eq("<p>a <strong>b</strong></p>\n<p><strong>c</strong></p>")
  end

  it 'ends an element at a wrong end tag as a browser does' do
    open_editor_as

    expect(through_the_editor('<p>a <b>b <i>c</b> d</i> e</p>'))
      .to eq('<p>a <strong>b <i>c</i></strong><i> d</i> e</p>')
    expect(through_the_editor('<b>bold<p>para</b> rest</p>'))
      .to eq("<p><strong>bold</strong></p>\n<p><strong>para</strong> rest</p>")
  end

  it 'stores the same content at a second save' do
    open_editor_as

    [unclosed, '<p>a <b>b <i>c</b> d</i> e</p>', '<b>bold<p>para</b> rest</p>'].each do |written|
      stored = through_the_editor(written)

      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # The editor gives TinyMCE the markup of the author when TinyMCE and a browser read the same elements
  # in it, with text in the same places. TinyMCE keeps a CDATA section, and the text of a tag with no end
  # at the end of the markup. In an svg element, a browser reads a CDATA section as text.
  it 'leaves markup as written when TinyMCE reads the same elements and text places as a browser' do
    open_editor_as

    ['<p>a <![CDATA[ b ]]> c</p>', '<p><![CDATA[ b ]]></p>', '<p><svg><![CDATA[ b ]]></svg></p>'].each do |written|
      expect(through_the_editor(written)).to eq(written)
    end
    expect(through_the_editor('<p>t</p><a href="/x')).to eq("<p>t</p>\n<p>&lt;a href=\"/x</p>")
  end

  # A quoted value of a tag with no end can hold a ">". TinyMCE keeps the text of such a tag too, and the text
  # of a comment with no end. When TinyMCE reads an element in that comment, the browser reading applies.
  it 'keeps the text of a tag or a comment with no end that holds a ">"' do
    open_editor_as

    { '<a title="a>b" href="/x' => '&lt;a title="a&gt;b" href="/x',
      '<img alt="a -> b" src="/x.png"' => '&lt;img alt="a -&gt; b" src="/x.png"',
      '<a title="<br>" href="/x' => '&lt;a title="&lt;br&gt;" href="/x',
      '<!-- x > y' => '&lt;!-- x &gt; y' }.each do |written, text|
      expect(through_the_editor("<p>t</p>#{written}")).to eq("<p>t</p>\n<p>#{text}</p>")
    end
    expect(through_the_editor('<p>t</p><!-- x > <br class="a">')).to eq("<p>t</p>\n<!-- x > <br class=\"a\">-->")
  end

  # The two readings have the same tags here. A browser puts the text after the wrong end tag into the
  # b element, before the table element.
  it 'stores text in the element that a browser puts it in when the tags are the same' do
    open_editor_as
    table = '<table><tbody><tr><td>x</td></tr></tbody>'
    stored = "<strong>stail#{table}</table></strong>"

    expect(through_the_editor("<b>s#{table}</b>tail").delete("\n")).to eq(stored)
    expect(through_the_editor("<b>s#{table}</b>tail<a href=\"/x").delete("\n")).to eq(stored)
    expect(through_the_editor(stored).delete("\n")).to eq(stored)
  end

  # A browser ends a processing instruction at its first ">", and a page shows the text after it.
  it 'stores the text after the first ">" of a processing instruction as a page shows it' do
    open_editor_as
    stored = through_the_editor('<p><?x a > b ?></p>')

    expect(stored.delete("\n")).to eq('<p><?x a ?> b ?&gt;</p>')
    expect(through_the_editor(stored)).to eq(stored)
  end

  # The design of the change, D5: when one end tag is wrong, the markup follows the browser in each place.
  it 'drops the text of a tag with no end at the end of the markup, as a browser does, after a wrong end tag' do
    open_editor_as

    expect(through_the_editor("#{unclosed}<a href=\"/x")).to eq(as_a_page)
  end

  # A page with scripts reads the content of a noscript element as text.
  it 'reads the content of a noscript element as a page with scripts reads it' do
    open_editor_as

    expect(through_the_editor('<p><noscript><b>on</noscript>t</p><p>u</p>').delete("\n"))
      .to eq('<p><noscript><b>on</noscript>t</p><p>u</p>')
  end

  # A browser ends "<!--->", a processing instruction and a CDATA section in HTML at their first ">". A
  # noscript element after that ">" is an element, and a page with scripts reads its content as text. In
  # an svg element, also directly in a foreignObject element, a CDATA section ends at "]]>".
  it 'reads a noscript element after a short comment, a CDATA section or a processing instruction as a page does' do
    open_editor_as

    { '<p>a</p><!---><noscript><b>x</noscript>--><p>c</p>' =>
        "<p>a</p>\n<noscript><b>x</noscript>\n<p>--&gt;</p>\n<p>c</p>",
      '<p>a</p><![CDATA[ y > <noscript><b>x</noscript> ]]><p>c</p>' =>
        "<p>a</p>\n<!--[CDATA[ y --><noscript><b>x</noscript>\n<p>]]&gt;</p>\n<p>c</p>",
      '<p><svg><![CDATA[ y > <noscript>b</noscript> ]]></svg></p><p>c</p>' =>
        "<p><svg><![CDATA[ y > <noscript>b</noscript> ]]></svg></p>\n<p>c</p>",
      '<p>one <i>two</p><svg><foreignObject><![CDATA[ y > <noscript>b</noscript> ]]></foreignObject></svg>' =>
        "<p>one <i>two</i></p>\n<p><i><svg><foreignobject> y &gt; &lt;noscript&gt;b&lt;/noscript&gt; " \
        '</foreignobject></svg></i></p>',
      '<p>a</p><?x y > <noscript><b>x</noscript> ?><p>c</p>' =>
        "<p>a</p>\n<?x y ?>\n<noscript><b>x</noscript>\n<p>?&gt;</p>\n<p>c</p>" }.each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
    end
  end

  # A browser reads a "/" directly after the name of a start tag as white space. It also reads an end tag
  # with white space before its ">". The search for noscript elements reads these tags as a browser does.
  # - A browser reads a quote after an attribute name with no "=" as a part of that name. So a noscript
  #   element after such a tag is an element, and its 10,001 span tags are text.
  it 'reads the content of a noscript element as text after a tag that TinyMCE does not read' do
    open_editor_as

    expect(through_the_editor('<svg><circle r="1"/></svg ><noscript><b>on</noscript><p>t</p>'))
      .to eq("<p><svg><circle r=\"1\"></circle></svg></p>\n<noscript><b>on</noscript>\n<p>t</p>")
    expect(through_the_editor('<p>x</p><noscript/class="a"><b>on</noscript><p>t</p>'))
      .to eq("<p>x</p>\n<noscript class=\"a\"><b>on</noscript>\n<p>t</p>")
    expect(read_by_browser?(%(<a b"><noscript>#{'<span>' * 10_001}</noscript><i c=" d>))).to be(true)
  end

  # A page with scripts reads a noscript element as raw text, and opens no i element again before it.
  it 'opens no formatting element again around a noscript element' do
    open_editor_as

    expect(through_the_editor('<p>one <i>two</p><noscript>x</noscript><p>three</p>'))
      .to eq("<p>one <i>two</i></p>\n<noscript>x</noscript>\n<p><i>three</i></p>")
  end

  # Past 512 open elements around an svg element, the search for noscript elements keeps no list of those
  # elements. It then ends no p element at a div start tag in the foreignObject element. So the p element
  # stays open for the search, which takes the CDATA section of the foreignObject element for HTML. The
  # content of the noscript element in that section then cannot come back after the read. TinyMCE then reads
  # the markup alone, as before the browser reading, and the content holds no mark of the editor.
  it 'reads the markup as TinyMCE when the content of a noscript element cannot come back' do
    open_editor_as
    written = "<p>one</p>#{'<span>' * 513}<svg><foreignObject><p>a<div>b</div>" \
              '<![CDATA[ y > <noscript>c</noscript> ]]></foreignObject></svg>'
    stored = through_the_editor(written)

    expect(stored).to include("<svg></svg><foreignobject></foreignobject>\n<p>a</p>\n<div>b</div>")
    expect(stored).not_to include('noscript')
  end

  # A browser opens a b element again that a div end tag ended, and the b end tag then ends it with the u
  # element. The search for noscript elements knows that. So it reads the CDATA section there as a browser
  # does, and the noscript tag in that section stays text.
  it 'reads a CDATA section of a foreignObject element after a formatting element that a browser opens again' do
    open_editor_as
    written = '<p>one <i>two</p><svg><foreignObject><div><b></div><u></b>' \
              '<![CDATA[ y > <noscript>c</noscript> ]]></foreignObject></svg>'
    text = ' y &gt; &lt;noscript&gt;c&lt;/noscript&gt; '
    stored = "<svg><foreignobject><div></div><u></u><u>#{text}</u></foreignobject></svg>"

    expect(through_the_editor(written)).to eq("<p>one <i>two</i></p>\n<p><i>#{stored}</i></p>")
  end

  # The search knows that a div or an hr start tag ends a p element in a foreignObject element. So it reads
  # the CDATA section there as a browser does, and the noscript tag in that section stays text.
  it 'reads a CDATA section of a foreignObject element after a p element that a start tag ended' do
    open_editor_as
    text = 'y &gt; &lt;noscript&gt;c&lt;/noscript&gt; '

    { '<div>b</div>' => '<div>b</div>', '<hr>' => '<hr />' }.each do |tag, kept|
      written = "<p>one <i>two</p><svg><foreignObject><p>a#{tag}<![CDATA[ y > <noscript>c</noscript> ]]>" \
                '</foreignObject></svg>'
      stored = "<svg><foreignobject><p>a</p>#{kept}#{text}</foreignobject></svg>"

      expect(through_the_editor(written)).to eq("<p>one <i>two</i></p>\n<p><i>#{stored}</i></p>")
    end
  end

  # The search reads the end tag of a title element of HTML as the end of that element only. So the title
  # element of svg around it stays open, and the noscript element in it is an element of HTML with raw text.
  # The b tag there opens no element, and the text after the svg element is not bold. TinyMCE ends the title
  # element of svg where a browser ends it, so the editor returns the markup as written. The text of the
  # noscript element keeps its characters, also at a second save.
  it 'keeps a title element of svg open at the end tag of a title element of HTML in it' do
    open_editor_as
    markup = '<svg><title><title></title><noscript><b>x</noscript></title></svg>'
    stored = "<p>a</p>\n<p>#{markup}</p>\n<p>c</p>"

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq(stored)
    expect(through_the_editor(stored)).to eq(stored)
  end

  # The search for noscript elements reads the text of a CDATA section in a foreignObject element. A browser
  # opens the b element again at that text, so the end tag of the foreignObject element ends nothing. The
  # noscript element after it is then an element of HTML with raw text, and the b tag in it opens no element.
  it 'reads a noscript element as HTML after the text of a CDATA section in a foreignObject element' do
    open_editor_as
    written = '<p>one <i>two</p><svg><foreignObject><p><b></p><![CDATA[y]]></foreignObject>' \
              '<noscript><b>x</noscript></svg><p>c</p>'
    stored = '<svg><foreignobject><br /><strong>y<noscript><b>x</noscript><p>c</p></strong></foreignobject></svg>'

    expect(through_the_editor(written)).to eq("<p>one <i>two</i></p>\n<p><i>#{stored}</i></p>")
  end

  # A browser reads a comment start with no end as a comment to the end of the markup. A noscript tag
  # after that start is text of that comment.
  it 'reads a noscript tag after a comment start with no end as text of that comment' do
    open_editor_as

    expect(through_the_editor('<p>a</p><!-- x <noscript>n</noscript><p>b</p>'))
      .to eq("<p>a</p>\n<!-- x <noscript>n</noscript><p>b</p>-->")
  end

  # In the text of a script element, "<!-->" ends the comment level that an earlier "<!--" started. So the
  # first "</script>" end tag below ends the script element. The noscript element and the div tags after
  # it are markup, and no script text.
  it 'ends the text of a script element after "<!-->" in that text, as a browser does' do
    open_editor_as

    ['<script><!--<!--><script></script>', '<script><!-- <!---> <script> </script>',
     '<script><!--<script><!--></script>'].each do |script|
      expect(through_the_editor("#{script}<noscript><b></noscript><p>c</p>"))
        .to eq("#{script}\n<noscript><b></noscript>\n<p>c</p>")
    end
    expect(read_by_browser?("<script><!--<!--><script></script>#{'<div>' * 10_001}")).to be(false)
  end

  # A tag with no ">" at the end of the markup is no tag for a browser. The search for noscript elements
  # stopped with an error there.
  it 'opens content that ends in a noscript or a script tag with no ">"' do
    open_editor_as

    expect(through_the_editor('<p>a</p><noscript')).to eq("<p>a</p>\n<p>&lt;noscript</p>")
    expect(through_the_editor('<noscript>x</noscript><p>a</p><script'))
      .to eq("<noscript>x</noscript>\n<p>a</p>\n<p>&lt;script</p>")
  end

  # A browser ends a p element before a block, and the end tag of that p element then makes an empty
  # paragraph (design D3). A save writes that paragraph as a br element.
  it 'stores the empty paragraph that a browser makes of a left-over end tag of a p element' do
    open_editor_as

    expect(through_the_editor('<p>a<div>b</div></p>')).to eq("<p>a</p>\n<div>b</div>\n<br />")
    expect(through_the_editor('<p>a</p><p></p><p>b</p>')).to eq("<p>a</p>\n<br />\n<p>b</p>")
  end

  # The design of the change, D4: a browser splits a link in a p element at a block in the link.
  it 'splits a link around a block in a p element as a browser does' do
    open_editor_as

    expect(through_the_editor('<p class="lead"><a href="/x">t<div>b</div></a></p>'))
      .to eq("<p class=\"lead\"><a href=\"/x\">t</a></p>\n<div><a href=\"/x\">b</a></div>\n<br />")
  end

  it 'reads markup that a script inserts at the caret as a browser reads it' do
    open_editor_as

    expect(insert_at_end('<p>one</p>',
                         '<p>a <i>b</p><p>c</p>').delete("\n")).to eq('<p>one</p><p>a <i>b</i></p><p><i>c</i></p>')
  end

  # Before a no-break space, TinyMCE adds a space after the marker of the caret. A browser must not put
  # the marker and that space into an element with no end tag.
  it 'adds no element at the caret of an insert over a selection before a no-break space' do
    open_editor_as

    content = page.evaluate_script(<<~JS, unclosed)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>x&nbsp;y</p>');
        editor.focus();
        var text = editor.getBody().querySelector('p').firstChild, range = editor.dom.createRng();
        range.setStart(text, 0);
        range.setEnd(text, 1);
        editor.selection.setRng(range);
        editor.insertContent(markup);
        return editor.getContent();
      })(arguments[0])
    JS

    expect(content).to eq("#{as_a_page}\n<p>y</p>")
  end

  # A browser drops the tag of a table cell outside a table. TinyMCE puts a cell of an insert into the
  # table of the caret, so the editor reads the cells as they are written.
  it 'inserts table cells as table cells' do
    open_editor_as

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<table><tbody><tr><td>a</td><td>b</td></tr><tr><td>c</td><td>d</td></tr></tbody></table>');
        editor.focus();
        var cells = editor.getBody().querySelectorAll('td'), range = editor.dom.createRng();
        range.setStart(cells[0], 0);
        range.setEnd(cells[1], 1);
        editor.selection.setRng(range);
        editor.insertContent('<td>n</td><td>m</td>');
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS

    expect(content).to include('<td>n</td><td>m</td>')
  end

  # The design of the change, D6: the dialog box lists the elements that a browser makes, and a kept paste
  # gets them with each handler.
  it 'reads a paste as a browser reads it, also a kept paste' do
    open_editor_as

    items, content = paste_and_keep('<p>a <i onclick="x()">b</p><p>c</p>')

    expect(items).to eq(['<i onclick="x()">', '<i onclick="x()">'])
    expect(content.delete("\n")).to eq('<p>written</p><p>a <i onclick="x()">b</i></p><p><i onclick="x()">c</i></p>')
  end

  # In a document with no window, the time of the parser of Chrome grows with the square of the number
  # of open elements (design D7). Above 10,000 open elements, TinyMCE reads the markup alone.
  it 'reads markup with more than 10,000 open elements as TinyMCE reads it' do
    open_editor_as
    started = lambda do |count|
      through_the_editor(unclosed + ('<a"q" @b>' * count)).start_with?(as_a_page)
    end

    expect(started.call(9_999)).to be(true)
    expect(started.call(10_000)).to be(false)
  end

  # A browser keeps a td, a tr and a tbody element open in each level of nested tables. A browser keeps a
  # li element open in each level of nested lists. The count of open elements counts them too. A li
  # element with no end tag ends at the next li element, so a long list counts one li element.
  it 'counts the open elements of nested tables and lists as a browser does' do
    open_editor_as

    expect(read_by_browser?('<table><tr><td>' * 2_499)).to be(true)
    expect(read_by_browser?('<table><tr><td>' * 2_501)).to be(false)
    expect(read_by_browser?('<ul><li>' * 4_999)).to be(true)
    expect(read_by_browser?('<ul><li>' * 5_001)).to be(false)
    expect(read_by_browser?("<ul>#{'<li>x' * 10_001}</ul>")).to be(true)
    expect(read_by_browser?("<table>#{'<tr><td><p>x</td>' * 6_000}</table>")).to be(true)
  end

  # Each markup below keeps more than 10,000 elements open in a browser, and TinyMCE reads it alone.
  # - A browser ends a tag name only at the white space of HTML, and U+00A0 is no such space.
  # - It reads a quote after an "=" that starts an attribute name as a part of that name.
  # - In a body, it ignores a td, a caption and a head tag, and also their end tags.
  # - It nests optgroup, rt and isindex elements.
  it 'counts the open elements that a browser keeps for tags that TinyMCE reads in another way' do
    open_editor_as
    spans = '<span>' * 10_001

    ["<span\u00a0></span>" * 10_001, %(<a ="> #{spans}<i title="">), %(<a x=="> #{spans}<i title="">),
     "<td>#{'<div>' * 5_000}</td>" * 3, "<caption>#{'<div>' * 5_000}</caption>" * 3,
     "<head>#{'<span>' * 5_000}</head>" * 3, '<optgroup>' * 10_001, '<rt>' * 10_001,
     '<isindex>' * 10_001].each do |markup|
      expect(read_by_browser?(markup)).to be(false), markup[0, 40]
    end
  end

  # Each markup below keeps more than 10,000 elements open in a browser too.
  # - After "<!--" and "<script" in the text of a script element, a browser reads on to the second "</script".
  # - A select element is a scope: an end tag after its start tag ends no element around it.
  # - A "/" at the end of a value with no quotes ends no SVG element.
  # - A browser has no tbody element in a caption, so it ignores a "</tbody>" end tag there.
  # - The end tag of an HTML element around an svg element ends that svg element.
  # - A span start tag ends an svg element, and a browser then ignores the "</svg>" end tag.
  # - It ignores the end tag of a foreignObject element when an HTML element is on top of that element.
  # - A div start tag ends a p element, so the "</p>" end tag after it ends no div element.
  # - A math start tag after that svg element makes a MathML element, and a tr tag in it makes an element.
  it 'counts the open elements that a browser keeps after an end tag that it ignores' do
    open_editor_as
    spans = '<span>' * 1_000
    ends = '</span>' * 1_000

    ["#{spans}<script><!--<script></script>#{ends}--></script>" * 11, "#{spans}<select>#{ends}</select>" * 11,
     "<svg>#{'<g c=d/>' * 10_001}", "<table><caption>#{spans}</tbody>" * 11,
     "<div><svg></div>#{'<span-x/>' * 10_001}", "<svg>#{spans}</svg>" * 11,
     '<svg><foreignObject><span>x</foreignObject>' * 3_400, '<p><div></p>' * 10_001,
     "<div><svg></div><math>#{'<tr>' * 10_001}"].each do |markup|
      expect(read_by_browser?(markup)).to be(false), markup[0, 40]
    end
    # A browser ends each of these elements, so it reads the markup.
    expect(read_by_browser?("#{spans}<script>a < b</script>#{ends}" * 11)).to be(true)
    expect(read_by_browser?("<svg>#{'<g c="d"/>' * 10_001}</svg>")).to be(true)
  end

  # Each markup below keeps more than 10,000 elements open in a browser too.
  # - A browser opens a b element that a span end tag ended again in the next span element, and it stays open.
  # - The same holds for a b element with no end tag in a paragraph, when white space follows the paragraph.
  # - A second a start tag ends the first a element, so the last "</a>" end tag ends no span element.
  # - A div start tag ends the p element, so the "</p>" end tag ends no span element after that div element.
  # - An input tag ends a select element, so the div element after it is no part of that select element.
  # - A MathML element with the name of an HTML block, such as address, ends at the end tag of the i element.
  # - In an svg element, a browser ignores the "</foreignObject>" end tag of an HTML foreignobject element.
  it 'counts the open elements that a start tag ends or keeps as a browser does' do
    open_editor_as

    ['<span><b></span>' * 10_001, "<p><b>x</p>\n" * 10_001, '<a><a></a><span></a>' * 10_001,
     '<p><div></div><span></p>' * 10_001, '<select><input><div>' * 10_001,
     "<i><math><address></i>#{'<g/>' * 10_001}",
     "<foreignObject><svg></foreignObject>#{'<input>' * 10_001}"].each do |markup|
      expect(read_by_browser?(markup)).to be(false), markup[0, 40]
    end
    # A browser ends each of these elements, so it reads the markup.
    expect(read_by_browser?('<p>a<div>b</div></p><ul><li>c<li>d</ul>' * 3_000)).to be(true)
  end

  # Each markup below keeps more than 10,000 elements open in a browser too.
  # - A browser ignores a form start tag after another one, so that tag ends no p element.
  # - The end tag of a formatting element reads eight blocks on top of that element at most. Each later
  #   element stays open, with a copy of the formatting element.
  # - A heading start tag ends one heading on top of it, and not each of them.
  # - With an svg element on top, a "</foreignObject>" end tag ends no MathML element.
  # - A browser adds a colgroup element for a col tag in a table element, and a template tag does not end it.
  # - With a template element open, Chrome ignores a form end tag.
  it 'counts the open elements that a browser keeps at a form tag, a heading tag and a formatting end tag' do
    open_editor_as
    spans = '<span>' * 100

    ["<p><form><p>#{"#{spans}<form><object><p>" * 101}", "<b>#{'<div>' * 9}#{spans}</b>" * 100,
     "<h1>#{'<i><h1></i>' * 1_200}<h1>#{'<span>' * 8_900}", '<math><foreignobject><mi><svg></foreignObject>' * 2_501,
     '<table><col><template>' * 3_400, "<template>#{'<form><dd></form>' * 5_001}"].each do |markup|
      expect(read_by_browser?(markup)).to be(false), markup[0, 40]
    end
  end

  # A browser keeps three formatting elements with the same name and attributes to open again. The second
  # "a" attribute of a tag is no attribute. So each b tag of the first markup is the same tag for a browser.
  it 'takes two formatting start tags with the same attributes as the same tag' do
    open_editor_as
    left_open = ->(attributes) { Array.new(400) { |i| "<p><b #{attributes.call(i)}>x</p>" }.join }

    expect(read_by_browser?(left_open.call(->(i) { %(a="1" a="#{i}") }))).to be(true)
    expect(read_by_browser?(left_open.call(->(i) { %(a="#{i}") }))).to be(false)
  end

  # Directly in a table element, a form tag makes an element that ends at once, also after a colgroup tag.
  # So the first markup below keeps 10,000 elements open: the table, the i element and the 9,998 span elements.
  it 'counts no open element for a form tag directly in a table element' do
    open_editor_as

    expect(read_by_browser?("<table><colgroup><form>#{'<span>' * 9_998}")).to be(true)
    expect(read_by_browser?("<table><colgroup><form>#{'<span>' * 9_999}")).to be(false)
  end

  # The count stops after a long search through its open elements. Each x-el end tag below searches 9,000
  # span elements, and the object element stops that search.
  it 'reads markup with many long searches through the open elements as TinyMCE reads it' do
    open_editor_as
    deep = "<x-el><object>#{'<span>' * 9_000}"

    expect(read_by_browser?(deep + ('</x-el>' * 100))).to be(true)
    expect(read_by_browser?(deep + ('</x-el>' * 1_000))).to be(false)
  end

  # The inert document also reads the content of a video element, to find a block in that content.
  # Above the limit of open elements, the editor makes no such document.
  it 'reads the content of a media element with more than 10,000 open elements as TinyMCE reads it' do
    open_editor_as

    expect(read_by_browser?("<video controls>#{'<span>' * 10_001}</video>")).to be(false)
    expect(read_by_browser?('<video controls><div>x</div></video>')).to be(true)
  end

  # The count knows whether a browser reads a tag as HTML or as SVG.
  # - A browser ends the p element in the foreignObject element before the div element. So the style tag
  #   after that foreignObject element makes an SVG element, and each div tag after it makes an element.
  # - An input tag at that place makes an SVG element too, and it stays open.
  it 'counts the HTML and the SVG elements after a foreignObject element as a browser does' do
    open_editor_as
    part = '<svg><foreignObject><p>x<div></div></foreignObject>'
    with_style = '<svg><foreignObject><div><style>p{}</style></div></foreignObject></svg>'

    ["#{part}<style>#{'<div>' * 10_001}", "#{part}#{'<input>' * 15_000}#{'</b>' * 15_000}"].each do |markup|
      expect(read_by_browser?(markup)).to be(false), markup[0, 60]
    end
    # A style element in a foreignObject element is an HTML element with text. Each of the 7,000 start tags
    # after it has its end tag, so the markup gets the browser reading.
    expect(read_by_browser?(with_style + ('<p>a <b>b</b></p>' * 3_500))).to be(true)
  end

  # The design of the change, D7: a template element can start with a table part, such as td. A browser
  # then reads the later tags with the rules of a table, and the count does not follow those rules. From
  # that tag, it counts each later start tag as an open element, and no end tag ends one.
  # - It takes each later formatting element as one that a browser opens again.
  # - It counts a table and a cell two times, for the tbody and tr elements that a browser adds.
  # - A browser ignores a table start tag there, so that tag ends no span element.
  # - It takes each b element that is open at that tag as one that a browser opens again too.
  it 'counts each later start tag as an open element after a table part at the start of a template element' do
    open_editor_as
    unknown = '<template><td><svg></td>'
    left_open = ->(count) { Array.new(count) { |i| %(<p><b class="c#{i}">x</p>) }.join }
    open_b = Array.new(300) { |i| %(<b class="c#{i}">) }.join

    expect(read_by_browser?(unknown + ('<span-x/>' * 10_001))).to be(false)
    expect(read_by_browser?(unknown + left_open.call(150))).to be(true)
    expect(read_by_browser?(unknown + left_open.call(400))).to be(false)
    expect(read_by_browser?(unknown + ('<table><td>' * 2_600))).to be(false)
    expect(read_by_browser?("<template><tr>#{"<table>#{'<span>' * 100}" * 101}")).to be(false)
    expect(read_by_browser?("<div>#{open_b}<template><td><svg></svg></td></template></div>#{'<p>x</p>' * 400}"))
      .to be(false)
  end

  # A template element can start with a table part. The count then takes each start tag as an open
  # element, to the end tag of that template element. The count goes to the end of the markup when a cell
  # is open at that end tag, or the element holds an svg tag. The editor then cannot know the elements
  # that a browser opens again after the element.
  it 'counts each start tag as open only to the end tag of a template element that starts with a table part' do
    open_editor_as
    paragraphs = '<p>x</p>' * 6_000
    row = ->(cell) { "<template><tr><td>#{cell}</td></tr></template>" }

    expect(read_by_browser?(row.call('<a href="#">a</a> <select><option>b</select>') + paragraphs)).to be(true)
    expect(read_by_browser?(row.call('<svg></svg>') + paragraphs)).to be(false)
    expect(read_by_browser?("<template><tr><td>a</template>#{paragraphs}")).to be(false)
    expect(read_by_browser?(row.call('<span>' * 10_001))).to be(false)
    # A browser opens no formatting element from outside the template element again in it. So the 150 b
    # elements that are open at its start tag do not count for the tags of its 250 cells.
    open_b = Array.new(150) { |i| %(<b class="c#{i}">) }.join
    expect(read_by_browser?("<div>#{open_b}<template><tr>#{'<td>x</td>' * 250}</template></div>")).to be(true)
  end

  # A template element can start with a table part, and the count then takes each start tag as an open
  # element. When it does so to the end of the markup, it also takes each formatting element that a block
  # ended as an open element. Such an element can open again after the end tag of the template element.
  # The markup below has 31 of them: the i element of each markup of this helper, and 30 b elements.
  it 'counts the formatting elements that can open again after a template element that starts with a table part' do
    open_editor_as
    ended = "<p>#{Array.new(30) { |i| %(<b class="c#{i}">) }.join}</p><div><template><col></template>"

    expect(read_by_browser?(ended + ('<span>' * 9_930))).to be(true)
    expect(read_by_browser?(ended + ('<span>' * 9_970))).to be(false)
  end

  # After another first start tag, a template element reads its tags as a body does. A browser ignores a
  # td tag there, so the td tags below open no element.
  it 'counts no element for a table part in a template element that starts with another tag' do
    open_editor_as

    expect(read_by_browser?("<template><p>x</p>#{'<td>x</td>' * 10_001}</template>")).to be(true)
  end

  # The inert document reads an insert in a template element. A td tag at the start of an insert makes an
  # element there, and its end tag ends the svg element. So each span-x tag after it makes an open element.
  it 'counts the open elements of an insert that starts with a table cell' do
    open_editor_as
    inserted = ->(count) { insert_at_end('<p>written</p>', "<td><svg></td>#{'<span-x/>' * count}#{unclosed}") }

    expect(inserted.call(10)).to include('<i>three</i>')
    expect(inserted.call(10_001)).not_to include('<i>three</i>')
  end

  # A browser opens a b element with no end tag again in each later paragraph. With many such elements
  # of different classes, the time of the parser grows with the square of their number at each paragraph.
  # So such markup keeps the reading of TinyMCE.
  it 'reads markup with many formatting elements that a browser opens again as TinyMCE reads it' do
    open_editor_as
    started = lambda do |count|
      through_the_editor(unclosed + Array.new(count) { |i| %(<p><b class="c#{i}">x</p>) }.join).start_with?(as_a_page)
    end

    expect(started.call(150)).to be(true)
    expect(started.call(400)).to be(false)
  end

  # The time of the parser of the inert document grows with the open elements at each token. So many tags
  # after thousands of open elements keep the reading of TinyMCE, also below 10,000 open elements.
  it 'reads markup with many tags after thousands of open elements as TinyMCE reads it' do
    open_editor_as

    expect(read_by_browser?("#{'<div>' * 9_000}#{'<p></p>' * 2_000}")).to be(true)
    expect(read_by_browser?("#{'<div>' * 9_000}#{'<p></p>' * 6_000}")).to be(false)
  end

  # TinyMCE stopped with an error for 9,000 nested elements. A browser nests 512 elements at most.
  it 'opens content with 9,000 i elements with no end tag' do
    open_editor_as

    expect(through_the_editor("<p>one</p>#{'<i>x' * 9000}").scan('<i>').size).to eq(9000)
  end

  # A form element gives each of its controls as a property under the name of the control. The read must
  # not stop with an error when the markup ends in such a form element.
  it 'reads markup that ends in a form element with a control named removeChild' do
    open_editor_as

    expect(through_the_editor('<p>a</p><form><input name="removeChild">'))
      .to eq("<p>a</p>\n<form><input name=\"removeChild\" type=\"text\" /></form>")
  end

  # A browser ignores a line feed directly after the start tag of a pre element.
  it 'keeps the first empty line of a pre element' do
    open_editor_as

    expect(through_the_editor("<pre>\n\na</pre>#{unclosed}")).to eq("<pre>\n\na</pre>\n#{as_a_page}")
  end

  # A browser opens the i element again in the pre element, after the line feed that it ignores. Its
  # markup for that pre element then starts with a tag. So the editor writes the ignored line feed before
  # that tag, and the pre element gets no line feed too many.
  it 'adds no line to a pre element after an i element with no end tag' do
    open_editor_as

    expect(through_the_editor("#{unclosed}<pre>\n\na</pre>")).to eq("#{as_a_page}\n<pre>\n<i>\na</i></pre>")
    expect(through_the_editor("#{unclosed}<pre>\na</pre>")).to eq("#{as_a_page}\n<pre>\n<i>a</i></pre>")
  end

  # A browser also ignores a line feed directly after the start tag of a textarea element, also a "&#10;"
  # reference. The inert document writes the text without it, so the editor puts that line feed back.
  it 'keeps the first empty line of a textarea element' do
    open_editor_as

    ['<textarea>&#10;&#10;y</textarea>', "<textarea>\n\ny</textarea>",
     "<textarea>&#10;\ny</textarea>"].each do |written|
      expect(through_the_editor(unclosed + written)).to eq("#{as_a_page}\n<p><textarea>\n\ny</textarea></p>")
    end
    expect(through_the_editor("#{unclosed}<textarea>\ny</textarea>"))
      .to eq("#{as_a_page}\n<p><textarea>\ny</textarea></p>")
  end

  # The editor marks a pre or textarea start tag before a line feed. The value of the last attribute can be
  # missing after its "=". The mark must not become that value.
  it 'reads markup as a browser with an attribute with no value at the end of a pre or textarea start tag' do
    open_editor_as

    expect(through_the_editor("#{unclosed}<pre class=>\nx</pre>"))
      .to eq("#{as_a_page}\n<pre class=\"\">\n<i>x</i></pre>")
    expect(through_the_editor("#{unclosed}<textarea name=>\nx</textarea>"))
      .to eq("#{as_a_page}\n<p><textarea name=\"\">\nx</textarea></p>")
  end

  # The text after a plaintext start tag goes into a pre element. A browser opens the i element again in
  # that element.
  it 'opens an i element with no end tag again in the pre element that takes the place of a plaintext element' do
    open_editor_as

    expect(through_the_editor("#{unclosed}<plaintext>x")).to eq("#{as_a_page}\n<pre><i>x</i></pre>")
  end

  it 'reads markup as TinyMCE reads it for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor(unclosed)).to eq("<p>one <i>two</i></p>\n<p>three</p>")
  end
end
