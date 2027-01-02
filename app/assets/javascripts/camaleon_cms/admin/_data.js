function cama_get_tinymce_settings(settings){
    if(!settings) settings = {};
    var def = {
        selector: ".tinymce_textarea",
        plugins: "advlist autolink lists link image charmap print preview hr anchor pagebreak searchreplace wordcount visualblocks visualchars code fullscreen insertdatetime media nonbreaking save table contextmenu directionality emoticons template paste textcolor colorpicker textpattern filemanager",
        menubar: "edit insert view format table tools",
        image_advtab: true,
        statusbar: true,
        paste: true,
        toolbar_items_size: 'small',
        content_css: tinymce_global_settings["custom_css"].join(","),
        convert_urls: false,
        // The HTML filter of the media plugin removes script, noscript and svg elements and on*
        // attributes from the content of video, audio, iframe and object elements, and writes their
        // style attributes again. It does this in the browser before the save, so the stored content
        // is not what the author wrote. Camaleon refuses unsafe content at the save and never changes
        // it (the remedy rule in docs/security/permissions.md). The document of the editor shows a
        // placeholder for a media element and runs no script of its content, with or without the
        // filter. Without the filter, the Preview command runs these scripts in a frame with
        // sandbox="allow-scripts". On Internet Explorer and the legacy Edge, that frame has no
        // sandbox. A media element inside an element with a data-ephox-embed-iri attribute gets no
        // placeholder and no filter.
        media_filter_html: false,
        //forced_root_block: '',
        extended_valid_elements: 'i[*],div[*],p[*],li[*],a[*],ol[*],ul[*],span[*]',
        toolbar: "bold italic | alignleft aligncenter alignright alignjustify | fontselect fontsizeselect | bullist numlist | outdent indent | undo redo | link unlink image media | forecolor backcolor | styleselect template "+tinymce_global_settings["custom_toolbar"].join(","),
        image_caption: true,
        language: CURRENT_LOCALE,
        relative_urls: false,
        remove_script_host: false,
        browser_spellcheck : true,
        language_url: tinymce_global_settings["language_url"],
        file_browser_callback: function(field_name, url, type, win) {
            $.fn.upload_filemanager({
                formats: type,
                selected: function(file, response){
                    $('#' + field_name).val(file.url);
                }
            });
        },
        fix_list_elements: true,
        setup: function (editor) {
            editor.on('blur', function () {
                tinymce.triggerSave();
                $('textarea#'+editor.id).trigger('change');
            });
            
            // The editor writes an empty paragraph with no attributes as a line break.
            // - The text of a script or a comment can contain "<p></p>". That text must not change.
            //   For this reason, the paragraphs are marked as elements, not found in the output text.
            // - The serializer of the editor parses the content, its filters change the parsed
            //   elements, and then it writes them. The filters for different element names run in
            //   the sequence in which the content names them first. Thus other filters can empty a
            //   paragraph after this filter, for example the filter that removes the last "br" of a
            //   block, or the filter that removes bookmarks.
            // - For this reason, this filter only gives each paragraph an attribute with a random
            //   value. The value is the same for all the content of one editor. No other filter
            //   reads this attribute, so the other filters change the same elements as before. A
            //   paragraph that has this attribute in the content keeps it and gets no mark.
            // - PostProcess gets the output text. A paragraph that has only this attribute and no
            //   content becomes a line break. Then the attribute is removed from all paragraphs.
            // - Without PostProcess (no_events, or a tree), the filter does nothing.
            var paragraph_mark = Math.random().toString(36).slice(2);
            var paragraph_mark_text = ' data-cama-paragraph="' + paragraph_mark + '"';
            // Some elements of the document get a mark of the editor, in an attribute such as
            // data-cama-block. A save removes each mark, also the mark of another editor, which a
            // copy can bring.
            // - The value of a mark is "cama-mark-" and then lower-case letters and digits. An
            //   attribute with such a name and another value is of the author, and stays.
            // - When the editor marks an element that has the attribute of the author, the mark holds
            //   the value of the author after a ":".
            var editorMark = 'cama-mark-' + paragraph_mark, anyMark = /^cama-mark-[0-9a-z]+(?::([\s\S]*))?$/;
            // The value of the author, or undefined when the attribute holds only a mark.
            var authorValue = function (value) {
                var found = typeof value === 'string' ? anyMark.exec(value) : null;
                return found ? found[1] : (value === null ? undefined : value);
            };
            var isMarked = function (value) { return value === editorMark || (typeof value === 'string' && value.indexOf(editorMark + ':') === 0); };
            var withMark = function (value) {
                value = authorValue(value);
                return value === undefined ? editorMark : editorMark + ':' + value;
            };
            var takeMarkOff = function (node, name) {
                var value = authorValue(node.attr(name));
                node.attr(name, value === undefined ? null : value);
            };
            var takeMarksOff = function (nodes, name) {
                for (var i = 0; i < nodes.length; i++) takeMarkOff(nodes[i], name);
            };
            editor.on('PreInit', function () {
                editor.serializer.addNodeFilter('p', function (nodes, name, args) {
                    if (args.no_events || args.format === 'tree') return;
                    for (var i = 0; i < nodes.length; i++) {
                        if (!('data-cama-paragraph' in nodes[i].attributes.map)) nodes[i].attr('data-cama-paragraph', paragraph_mark);
                    }
                });
                // The mark that the editor of a trusted role gives a div element (below).
                editor.serializer.addAttributeFilter('data-cama-block', takeMarksOff);
                // The mark that the editor of a trusted role gives a p element (below).
                editor.serializer.addAttributeFilter('data-cama-root', takeMarksOff);
                // The empty paragraph that an insert left at the end of the content (below).
                editor.serializer.addNodeFilter('p', function (nodes) {
                    for (var i = 0; i < nodes.length; i++) {
                        if (nodes[i].parent && isMarked(nodes[i].attr('data-cama-rest')) && holdsNothing(nodes[i])) nodes[i].remove();
                    }
                });
                editor.serializer.addAttributeFilter('data-cama-rest', takeMarksOff);
                // The mark of an element with an empty class attribute (below). At a save, it
                // becomes that attribute again.
                editor.serializer.addAttributeFilter('data-cama-class', function (nodes, name) {
                    for (var i = 0; i < nodes.length; i++) emptyClassOf(nodes[i], name);
                });
                // A browser ignores one line feed directly after the start tag of a pre or textarea
                // element. The serializer wrote the text of such an element as the document holds
                // it. So each save removed one line feed from the start of that text. The
                // serializer now writes one more line feed before such a text.
                // - The parser marks an element whose markup has a line feed directly after the
                //   start tag (below). The serializer writes that line feed again, and removes
                //   the mark.
                // - A browser keeps that line feed in an SVG or a MathML element with one of those
                //   names. So such an element gets no line feed (notHtml, below).
                // - A command can give a marked element another name, such as p. So the mark goes
                //   from each element.
                editor.serializer.addNodeFilter('pre,textarea', function (nodes) {
                    for (var i = 0; i < nodes.length; i++) {
                        var node = nodes[i], first = node.firstChild, marked = isMarked(node.attr('data-cama-lf'));
                        if (node.attr('data-cama-lf') !== undefined) takeMarkOff(node, 'data-cama-lf');
                        if (notHtml(node)) continue;
                        if (first && first.type === 3) {
                            if (marked || startsWithLineFeed(first.value)) first.value = '\n' + first.value;
                        } else if (marked) {
                            var lineFeed = new tinymce.html.Node('#text', 3);
                            lineFeed.value = '\n';
                            if (first) node.insert(lineFeed, first, true);
                            else node.append(lineFeed);
                        }
                    }
                });
                editor.serializer.addAttributeFilter('data-cama-lf', takeMarksOff);
            });
            editor.on('PostProcess', function (e) {
                e.content = e.content.split('<p' + paragraph_mark_text + '></p>').join('<br />').split(paragraph_mark_text).join('');
            });
            // An insert of a block at the end of a paragraph splits that paragraph. When the block has
            // no place for the caret, TinyMCE keeps the empty second part, so that the author can
            // type there. Examples are an hr element, and a list whose items have no text. A save
            // stored that part as an empty line after the block.
            // - So that part gets an attribute with the mark of the editor. A save does not store a
            //   part with the mark and no content.
            // - The caret can also go into an empty paragraph of the author after the block. Such a
            //   paragraph gets no mark. After the insert, the elements alone do not tell it, because TinyMCE
            //   can make new ones of the author's. So before the insert, the elements around the caret get
            //   a token (giveTokens, below).
            // - An insert of an element that TinyMCE removes leaves the caret in the same place, and
            //   then gives no mark either.
            // - TinyMCE makes a non-breaking space of a space at the end of an insert. A part with only
            //   that space is empty too.
            // - At the Enter key, TinyMCE copies the attributes of a block into the new block. The
            //   author then wants each empty line. So a new block gets no mark of this kind, and the
            //   mark of the empty part before it goes too.
            // True for a node with no content, or with only white space or one br element.
            // - A comment, a non-breaking space and a br element with an attribute are content.
            // - TinyMCE puts an element of its own at the caret, for example after the Bold command, and
            //   such an element is no content. The text that the author then types goes into it, and that
            //   text is content. So the test reads the nodes of that element (ofCaret).
            var holdsNothing = function (node, ofCaret) {
                for (var child = node.firstChild, breaks = 0; child; child = child.next) {
                    if (child.type === 3) {
                        if (/[^ \t\r\n]/.test(child.value)) return false;
                    } else if (child.type === 1 && !child.shortEnded && (ofCaret || 'data-mce-type' in child.attributes.map)) {
                        if (!holdsNothing(child, true)) return false;
                    } else if (child.name !== 'br' || child.attributes.length || ++breaks > 1) {
                        return false;
                    }
                }
                return true;
            };
            // True for markup that ends with a p element with no content. The pattern reads the markup
            // from its last "<p" on. A search from each "<p" took very long for markup with many of them.
            var emptyParagraph = /^<p(?:\s[^>]*)?>(?:\s|&nbsp;|<br[^>]*>)*<\/p>\s*$/i;
            var endsWithParagraph = function (markup) {
                var last = Math.max(markup.lastIndexOf('<p'), markup.lastIndexOf('<P'));
                return last >= 0 && emptyParagraph.test(markup.slice(last));
            };
            // The tokens of an insert stand in one attribute of an element, for the time of the insert. TinyMCE
            // copies each attribute but id to each part of a split block, and to each new element that it
            // makes of an old one.
            // - The name of the attribute has the mark of the editor. No save and no undo level holds the
            //   attribute (addTempAttr).
            // - A token is a letter and the number of the insert. A listener can insert content during an
            //   insert, so an element can have the tokens of two inserts.
            var tokenName = 'data-cama-insert-' + paragraph_mark, inserts = [], insertNumber = 0;
            var attributeOf = function (element, name) { return Element.prototype.getAttribute.call(element, name); };
            var giveToken = function (element, token) {
                if (element) Element.prototype.setAttribute.call(element, tokenName, (attributeOf(element, tokenName) || '') + token + ' ');
            };
            // Takes the tokens of that insert away, and returns the elements of each letter in the sequence of
            // the document.
            var takeTokens = function (number) {
                var found = { a: [], b: [], c: [], s: [] };
                [].forEach.call(editor.getBody().querySelectorAll('[' + tokenName + ']'), function (element) {
                    var left = attributeOf(element, tokenName).split(' ').filter(function (token) {
                        if (token.slice(1) === String(number)) found[token.charAt(0)].push(element);
                        return token && token.slice(1) !== String(number);
                    });
                    Element.prototype.removeAttribute.call(element, tokenName);
                    tinymce.each(left, function (token) { giveToken(element, token); });
                });
                return found;
            };
            // True for an attribute that is not of TinyMCE or of the editor. TinyMCE gives each element of an
            // insert an attribute with a data-mce- name. The editor gives the tokens of an insert (tokenName).
            var ofAuthor = function (attribute) { return attribute.name !== tokenName && attribute.name.indexOf('data-mce-') !== 0; };
            var blockOf = function (element) { return editor.dom.getParent(element, editor.dom.isBlock); };
            var elementBefore = function (node) {
                do node = previousOf(node); while (node && nodeTypeOf(node) !== 1);
                return node;
            };
            // True for a text node, or an element with no child nodes, that is content of the author. An empty a
            // element, or an empty element in getTextInlineElements, such as span, is no content when it has no
            // attribute of the author.
            var shows = /[^ \t\r\n\f\u00a0\ufeff\u200b]/;
            var isContent = function (node) {
                var tag = nodeNameOf(node);
                if (nodeTypeOf(node) === 3) return !showsNoContent.test(nodeNameOf(parentOf(node))) && shows.test(node.nodeValue);
                if (tag === 'BR' || childrenOf(node).length || showsNoContent.test(tag)) return false;
                return (tag !== 'A' && !hasOwn(editor.schema.getTextInlineElements(), tag)) || [].some.call(node.attributes, ofAuthor);
            };
            var holdsContent = function (element) {
                var walker = editor.getDoc().createTreeWalker(element, 5, null, false), node;
                while ((node = walker.nextNode())) if (isContent(node)) return true;
                return false;
            };
            // Gives the tokens of an insert:
            // - "s" is for the block at the caret. Each part of that block then has the token.
            // - "c" is for each element around that block, and "b" for the element before it.
            // - "a" is for each p element of the author in which TinyMCE can put the caret. With nothing after the
            //   caret in its block, TinyMCE puts it in the next text or before the next br element. So the loop
            //   reads the nodes after the caret, up to that one.
            // A true value of insert.whole says that nothing of the author stands after the caret in its block.
            var giveTokens = function (insert) {
                var range = editor.selection.getRng(), node = range.startContainer, offset = range.startOffset;
                var block = blockOf(editor.selection.getStart()), body = editor.getBody();
                insert.id = block ? attributeOf(block, 'id') : null;
                insert.atEnd = !sidesOfCaret().after;
                if (block) {
                    giveToken(block, 's' + insert.number);
                    giveToken(elementBefore(block), 'b' + insert.number);
                    for (var around = parentOf(block); around && around !== body; around = parentOf(around)) giveToken(around, 'c' + insert.number);
                }
                var walker = editor.getDoc().createTreeWalker(body, 5, null, false), next = node;
                insert.whole = nodeTypeOf(node) !== 3 || !shows.test(node.nodeValue.slice(offset));
                if (nodeTypeOf(node) === 1 && offset) for (next = childrenOf(node)[offset - 1]; childrenOf(next).length;) next = childrenOf(next)[childrenOf(next).length - 1];
                walker.currentNode = next;
                while ((next = walker.nextNode())) {
                    var text = nodeTypeOf(next) === 3, tag = nodeNameOf(next), inside = !!block && Node.prototype.contains.call(block, next);
                    if (tag === 'P') giveToken(next, 'a' + insert.number);
                    var content = isContent(next);
                    if (inside && content) insert.whole = false;
                    if (text ? content : tag === 'BR' && !inside) break;
                }
            };
            // TinyMCE first deletes the selected content, then it parses its marker for the caret, and then it
            // puts the insert into the document. A delete can remove a block, or join two blocks, and an
            // attribute on a div element changes that. So the elements get the tokens at that parse.
            editor.on('PreInit', function () {
                editor.serializer.addTempAttr(tokenName);
                editor.parser.addAttributeFilter('id', function (nodes) {
                    var insert = inserts[inserts.length - 1];
                    if (!insert || insert.number || !nodes.some(function (node) { return node.attr('id') === 'mce_marker'; })) return;
                    insert.number = ++insertNumber;
                    giveTokens(insert);
                });
            });
            editor.on('BeforeExecCommand', function (e) { if (String(e.command).toLowerCase() === 'mceinsertcontent') inserts.push({ paste: !!e.value && e.value.paste === true }); });
            // TinyMCE fires no ExecCommand event for an insert that stops with an error. The tokens of such an
            // insert go here.
            var execCommand = editor.execCommand;
            editor.execCommand = function () {
                var running = inserts.length;
                try { return execCommand.apply(this, arguments); } finally {
                    while (inserts.length > running) {
                        var stopped = inserts.pop().number;
                        if (stopped && editor.getBody()) takeTokens(stopped);
                    }
                }
            };
            editor.on('ExecCommand', function (e) {
                if (String(e.command).toLowerCase() !== 'mceinsertcontent') return;
                var value = e.value && typeof e.value === 'object' ? e.value.content : e.value, insert = inserts.pop();
                if (!insert || !insert.number) return;
                var tokens = takeTokens(insert.number);
                if (typeof value !== 'string') return;
                var blocks = editor.schema.getBlockElements(), rawText = editor.schema.getSpecialElements();
                var source = value + '>', found, block = false;
                markupToken.lastIndex = 0;
                while (!block && (found = markupToken.exec(source)) && markupToken.lastIndex <= value.length) {
                    var name = found[1] ? found[1].toLowerCase() : '', endTag = hasOwn(rawText, name) && rawText[name];
                    block = hasOwn(blocks, name);
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = markupToken.lastIndex;
                        var closed = endTag.exec(value);
                        markupToken.lastIndex = closed ? closed.index + closed[0].length : value.length;
                    }
                }
                if (!block) return;
                // TinyMCE gives the id attribute of a split block to its last part, or drops it with that part. That
                // attribute can be the target of a link. So the first part gets it back. A last part with content
                // of the author keeps it. A paste of a list gives it to each part, and only one part keeps it.
                // At the split, TinyMCE removes some empty elements, such as small. The last part is then empty.
                var withId = tokens.s.filter(function (part) { return insert.id !== null && attributeOf(part, 'id') === insert.id; });
                var keeper = insert.whole || !withId.length || !holdsContent(withId[0]) ? tokens.s[0] : withId[0];
                if (insert.id !== null && keeper) {
                    tinymce.each(withId, function (part) { if (part !== keeper) Element.prototype.removeAttribute.call(part, 'id'); });
                    if (withId.indexOf(keeper) < 0) Element.prototype.setAttribute.call(keeper, 'id', insert.id);
                }
                // The empty part stands beside the block of the caret, or in that block when TinyMCE does not split it,
                // such as an li element. After an insert of nothing, the element before it is the same one. A save
                // also stores the empty part of a heading, as before.
                var rest = blockOf(editor.selection.getStart()), parent = rest && parentOf(rest), before = rest && elementBefore(rest);
                if (!rest || nodeNameOf(rest) !== 'P' || !previousOf(rest) || tokens.a.indexOf(rest) >= 0) return;
                if (parent !== editor.getBody() && tokens.c.concat(tokens.s).indexOf(parent) < 0) return;
                if (tokens.s.indexOf(rest) >= 0 && (!before || tokens.b.indexOf(before) >= 0)) return;
                // The text {$caret} in the markup tells TinyMCE where to put the caret.
                if (endsWithParagraph(value) || /\{\$caret\}\s*\S/.test(value)) return;
                // With the caret before a block, a br element at the end of the insert is an empty line of the author.
                var lastTag = value.slice(value.lastIndexOf('<'));
                if (tokens.s.indexOf(rest) < 0 && nextOf(rest) && /^<br(?:\s[^>]*)?>\s*$/i.test(lastTag)) return;
                // After an insert that ends with white space, TinyMCE leaves a non-breaking space in that part, also in
                // an element such as strong. With nothing of the author after the caret on its line, that space
                // goes, also beside a br element. A start tag before that space is an element of the insert.
                var leaves = [], walker = editor.getDoc().createTreeWalker(rest, NodeFilter.SHOW_ALL, null, false), leaf, started = /^<([a-z][^\s\/>]*)(?:[\s\/][^>]*)?>\s+$/i.exec(lastTag);
                while ((leaf = walker.nextNode())) {
                    if (childrenOf(leaf).length) continue;
                    if (nodeNameOf(leaf) !== 'BR' || leaf.attributes.length > (leaf.hasAttribute('data-mce-bogus') ? 1 : 0)) leaves.push(leaf);
                }
                var breaks = Element.prototype.querySelectorAll.call(rest, 'br').length;
                var ownElement = !!started && !hasOwn(editor.schema.getShortEndedElements(), started[1].toLowerCase()) && !!Element.prototype.querySelector.call(rest, ':not(br)');
                if (breaks < 2 && !ownElement && insert.atEnd && /[ \t\r\n]$/.test(value) && leaves.length === 1 && leaves[0].nodeValue === '\u00a0') {
                    editor.dom.setHTML(rest, '<br data-mce-bogus="1">');
                    editor.selection.setCursorLocation(rest, 0);
                }
                if (breaks > 1 || Element.prototype.querySelector.call(rest, ':not(br)')) return;
                // After an insert in an empty paragraph, there is no first part, and the last part stays with its
                // id attribute.
                if (/[^ \t\r\n]/.test(rest.textContent) || rest.hasAttribute('id')) return;
                rest.setAttribute('data-cama-rest', withMark(rest.getAttribute('data-cama-rest')));
            });
            editor.on('NewBlock', function (e) {
                var takeOff = function (block, name) {
                    if (!block || block.nodeType !== 1 || !isMarked(block.getAttribute(name))) return;
                    var value = authorValue(block.getAttribute(name));
                    if (value === undefined) block.removeAttribute(name);
                    else block.setAttribute(name, value);
                };
                tinymce.each(['data-cama-rest', 'data-cama-root', 'data-cama-block'], function (name) { takeOff(e.newBlock, name); });
                var before = e.newBlock && e.newBlock.previousSibling;
                takeOff(before, 'data-cama-rest');
                // That part can also be a copy of the p element of the editor around a script element.
                if (before && before.nodeType === 1 && !Element.prototype.querySelector.call(before, ':not(br)')) takeOff(before, 'data-cama-root');
            });
            // TinyMCE keeps each undo level as the markup of its document, and a browser reads that
            // markup again at an undo or a redo. A browser ignores one line feed directly after the
            // start tag of a pre or textarea element. So an undo removed one line feed from an empty
            // first line of such an element. The markup of a level now gets one more line feed there
            // (lineFeedForBrowser, below).
            // - TinyMCE compares a stored level with the markup of its document, for its dirty flag
            //   and for its Undo button. So a stored level stays as TinyMCE made it. It gets the
            //   line feed when TinyMCE writes it into the document. TinyMCE does so in the undo,
            //   redo and extra methods of the undo manager.
            // - TinyMCE keeps content with an iframe element as fragments, and writes them with no
            //   event. So those fragments get the line feed when TinyMCE stores them.
            // - A reset of the form writes the content of the start (startContent) in the same way. The
            //   Cancel command of the save plugin (mceCancel) gives that content to the parser of the
            //   editor. Each of them needs the line feed, so that property holds it.
            var writesLevel = 0;
            editor.on('BeforeAddUndo', function (e) {
                var fragments = e.level && e.level.fragments;
                for (var f = 0; fragments && f < fragments.length; f++) fragments[f] = lineFeedForBrowser(fragments[f]);
            });
            editor.on('BeforeSetContent', function (e) {
                if (writesLevel > 0 && e.format === 'raw' && typeof e.content === 'string') e.content = lineFeedForBrowser(e.content);
            });
            // True when TinyMCE reads the token that starts at that place as markup. After the end of raw
            // text, TinyMCE reads no open comment, and reads an added end as text. So only such a token gets
            // its end. A token in raw text counts too, when that text goes up to the end of the markup.
            var readsToEnd = function (markup, at) {
                var probe = '<wbr data-cama-probe="' + paragraph_mark + '">', tail = probe + markup.slice(at), cut = false;
                var inToken = function (value) { if (String(value).indexOf(probe) >= 0) cut = true; };
                try {
                    new tinymce.html.SaxParser({
                        validate: false, comment: inToken, cdata: inToken, pi: function (name, value) { inToken(value); }, doctype: inToken,
                        text: function (value, raw) { if (raw && value.indexOf(probe) >= 0 && value.slice(-tail.length) !== tail) cut = true; }
                    }, editor.schema).parse(markup.slice(0, at) + tail);
                } catch (error) { return false; }
                return !cut;
            };
            // The name of the element whose content TinyMCE reads as raw text at the end of that markup, such as
            // textarea. Else an empty String. The result is null when the parser of TinyMCE stops with an error.
            var rawTextAtEnd = function (markup) {
                var probe = '<wbr data-cama-probe="' + paragraph_mark + '">', last = '', unclosed = '';
                try {
                    new tinymce.html.SaxParser({
                        validate: false,
                        start: function (name) { last = name; },
                        text: function (value, raw) { if (raw && value.slice(-probe.length) === probe) unclosed = last; }
                    }, editor.schema).parse(markup + probe);
                } catch (error) { return null; }
                return unclosed;
            };
            // True when TinyMCE reads that place of the markup as raw text, such as the text of a textarea element.
            // With "toEnd", that raw text must also go up to the end of the markup.
            var readsRaw = function (markup, at, toEnd) {
                var probe = '<wbr data-cama-probe="' + paragraph_mark + '">', raw = false, rest = probe + markup.slice(at);
                try {
                    new tinymce.html.SaxParser({
                        validate: false,
                        text: function (value, isRaw) {
                            if (isRaw && value.indexOf(probe) >= 0 && (!toEnd || value.slice(-rest.length) === rest)) raw = true;
                        }
                    }, editor.schema).parse(markup.slice(0, at) + probe + markup.slice(at));
                } catch (error) { return false; }
                return raw;
            };
            // True when two conditions hold. That place is in an element of svg or MathML whose content TinyMCE
            // reads as text. No end tag of its own ends that element: another tag ends it, such as the end tag of
            // the svg element (scriptsOf, texts). TinyMCE reads the first such element around that place.
            var endsWithNoEndTag = function (markup, at) {
                var texts = scriptsOf(markup).texts;
                for (var t = 0; t < texts.length && texts[t].text <= at; t++) {
                    if (!texts[t].end || at <= texts[t].end.index) return !texts[t].end || !texts[t].end.length;
                }
                return false;
            };
            // A template element can ignore a script start tag (scriptsOf). For TinyMCE, the text of that script
            // goes up to the end tag of the template element. TinyMCE drops the col tag of that template element
            // at a save, and a browser then reads that text as markup. An element with raw text and no end tag
            // in it, such as noscript, then takes the content after it. So that element gets its end tag at the
            // end of that text.
            // - The second search reads the text as a browser reads it then: in a template element with no col tag.
            // - The editor of a role that is not trusted removes the script with its text, so it needs no end.
            // - No tag ends a plaintext element, and the search gives no name for it. So that element gets no end
            //   tag.
            // - An open comment in that text gets no end either. A browser reads that comment up to the end of the
            //   content, with the col tag or without it.
            // - The browser reading of a trusted role drops the text that such a template element ignores
            //   (withoutNoscript). So this step changes only markup that this reading leaves as it is.
            var endsIgnoredText = function (markup) {
                var parts = [], until = -1;
                tinymce.each(scriptsOf(markup).scripts, function (script) {
                    if (script.level === undefined || script.text < until) return;
                    parts.push([script.at, until = script.end ? script.end.index : markup.length]);
                });
                var out = '', from = 0;
                tinymce.each(parts, function (part) {
                    var open = scriptsOf('<template>' + markup.slice(part[0], part[1]), true).openText;
                    out += markup.slice(from, from = part[1]) + (open && open !== 'script' ? '</' + open + '>' : '');
                });
                return out + markup.slice(from);
            };
            // True when TinyMCE reads a tag at that place of the markup. It reads none in a comment or in a CDATA
            // section, and its own rules give the end of those.
            var readsTag = function (markup, at) {
                var read = false;
                try {
                    new tinymce.html.SaxParser({
                        validate: false,
                        start: function (name, attrs) { if (name === 'wbr' && attrs.map['data-cama-probe'] === paragraph_mark) read = true; }
                    }, editor.schema).parse(markup.slice(0, at) + '<wbr data-cama-probe="' + paragraph_mark + '">' + markup.slice(at));
                } catch (error) { return false; }
                return read;
            };
            // A browser reads each character after a plaintext start tag as text, up to the end of the page. No
            // tag ends that element. TinyMCE reads that text as markup, and writes a plaintext end tag after it.
            // A page then showed that end tag as text, and the tags that TinyMCE wrote again. So the text goes into
            // a pre element, with the attributes of the plaintext tag. A browser gives both elements the same
            // default style, and shows the same text.
            // - The search finds the plaintext start tag that a browser reads (scriptsOf, tailPlain). An inert
            //   document reads the markup too. Its plaintext element must hold the same text, else the markup stays
            //   as it is.
            // - A page reads the content of a noscript element as text, and the inert document reads it as markup.
            //   So that document gets each noscript element before the plaintext start tag with no content
            //   (scriptsOf, noscripts).
            // - For a role that is not trusted, TinyMCE keeps a noscript element of svg or MathML as an element
            //   of HTML. At a save, TinyMCE can write each character reference in its text as its character. The
            //   text of the pre element then became markup. So for that role, the markup in such a noscript
            //   element stays as it is. A save of a trusted role keeps that text as written (noscriptAsWritten).
            // - The parser of the inert document is slow for some markup (slowToRead). That markup stays as it
            //   is too.
            // - A browser ignores a line feed directly after a pre start tag. So a text that starts with a line
            //   feed gets one more.
            // - A paste gets the pre element before the first step of the paste reads it (keepFirstInMarkup).
            // - TinyMCE can read a plaintext start tag where a browser reads none, or in markup that stayed as
            //   it was. The document of the editor then read the marker of an insert as text of that element.
            //   So the parser of the editor makes a pre element of each plaintext element of HTML that it reads.
            //   That element holds the content that TinyMCE read (PreInit, below).
            var plainStart = /<plaintext(?=[\t\n\f\r \/>])/i, htmlSpace = 'http://www.w3.org/1999/xhtml';
            // The plaintext element of HTML in that tree, or null. A browser reads one such start tag at most: no
            // tag comes after it. A form element gives each of its controls as a property under the name of the
            // control, also under a name such as "content" (domGetter). So the search asks only its own root
            // and the content of a template element for elements. It reads a property only of those two kinds
            // of element.
            var plainElement = function (root) {
                for (var roots = [root]; roots.length;) {
                    var found = roots.pop().querySelectorAll('plaintext, template');
                    for (var n = 0; n < found.length; n++) {
                        if (found[n].namespaceURI !== htmlSpace) continue;
                        if (found[n].localName === 'plaintext') return found[n];
                        roots.push(found[n].content);
                    }
                }
                return null;
            };
            // True when the parser of the inert document needs a long time for that markup. Its time grows with
            // the square of the number of open elements. It grows faster with formatting elements to open again.
            // With 200 paragraphs that each leave a b element of another class open, it is 0.2 seconds. With
            // 600, it is 20 seconds.
            // - The count is not exact. It reads each tag, also in a comment, and it knows no rule that ends
            //   an element with no end tag.
            // - The reading of a trusted role has an exact count for its own parse (opensTooMany). The editor
            //   of another role does not have that count.
            var formattingName = /^(a|b|big|code|em|font|i|nobr|s|small|strike|strong|tt|u)$/;
            var slowToRead = function (markup) {
                var tags = /<(\/?)([a-z][^\t\n\f\r \/>]*)/gi, open = 0, most = 0, again = 0, count = 0, tag;
                while ((tag = tags.exec(markup))) {
                    var name = lowerCase(tag[2]), step = tag[1] ? -1 : 1;
                    if (voidElements.test(name)) continue;
                    count++;
                    most = Math.max(most, open = Math.max(0, open + step));
                    if (formattingName.test(name) && (again = Math.max(0, again + step)) > 100) return true;
                }
                return most > 10000 || count * most > 100000000;
            };
            var plainAsPre = function (markup) {
                if (!plainStart.test(markup)) return markup;
                // At a caret in an element of svg or MathML, a page can read the tag after that element
                // (inTwoParts).
                return inTwoParts(markup, caretContext, function (part, context) {
                    var outer = caretContext;
                    caretContext = context;
                    try { return preOfPlain(part); } finally { caretContext = outer; }
                });
            };
            var preOfPlain = function (markup) {
                if (!plainStart.test(markup)) return markup;
                // The search keeps its last result (scriptSearch). This step asks for a search of all the markup, and
                // the listener asks for a search that can stop early. So the kept result stays as it was.
                var kept = scriptSearch, found = scriptsOf(markup, true);
                scriptSearch = kept;
                if (!found.tail || !found.tailPlain) return markup;
                if (!trusted && rawTextAtEnd(markup.slice(0, found.tail[0])) === 'noscript') return markup;
                // A browser reads a carriage return as a line feed, and a NUL character in that text as U+FFFD.
                var text = markup.slice(found.tailPlain).replace(/\r\n?/g, '\n').replace(/\0/g, '\uFFFD');
                var reader = inertDocument.createElement('div'), start = '<pre', read = '', from = 0;
                // At a caret in an element of svg or MathML, a browser reads the markup in that element. There, a
                // plaintext tag can start an element of svg, or the text of a title element. So the reader is
                // then a copy of the elements around the caret (caretContext).
                if (caretContext) {
                    reader.innerHTML = caretContext.join('');
                    while (reader.lastChild) reader = reader.lastChild;
                }
                tinymce.each(found.noscripts, function (content) {
                    read += markup.slice(from, content[0]);
                    from = content[1];
                });
                read += markup.slice(from, found.tail[0]);
                if (slowToRead(read)) return markup;
                reader.innerHTML = read + markup.slice(found.tail[0]);
                var element = plainElement(reader);
                if (!element || element.textContent !== text) return markup;
                // TinyMCE writes a no-break space into an empty pre element. A plaintext element with no text shows
                // nothing, so its tag leaves the markup.
                if (!text) return markup.slice(0, found.tail[0]);
                // A browser can read a quote or "<" in a name. TinyMCE reads another attribute from such a name, and
                // the reading of a trusted role keeps the name. So only that role gets such a name.
                for (var a = 0; a < element.attributes.length; a++) {
                    var attribute = element.attributes[a];
                    if (trusted || /^[^\s"'<>\/=]+$/.test(attribute.name)) start += ' ' + attribute.name + '="' + attribute.value.replace(/&/g, '&amp;').replace(/"/g, '&quot;') + '"';
                }
                text = text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
                return markup.slice(0, found.tail[0]) + start + '>' + (text.charAt(0) === '\n' ? '\n' : '') + text + '</pre>';
            };
            // TinyMCE can parse an insert two times. The first parse keeps an element in a wrong place with its
            // text, such as a title or style element. For a role that is not trusted, the second parse reads that
            // result with no svg element around it. It then ended such an element at its first end tag, and read
            // the text after that tag as markup. An audio element with no end tag there took the content after
            // the caret.
            //
            // TinyMCE keeps no such element for that role. So an insert of that role loses each such element of
            // svg or MathML first, up to where a browser ends it.
            // - An element that TinyMCE keeps for that role stays (keepsAsHtml).
            // - The settings of a page can permit an svg or math element for that role. An element in it stays
            //   when a browser ends it at its first end tag, because TinyMCE ends it there too (keptInForeign).
            // - In the raw text of an element that TinyMCE keeps, the markup stays as it is (placesInRaw).
            // - The search can stop before the end of such an element. TinyMCE then ends it with its own RegExp
            //   (rawTextEndPattern), so the element stays.
            //
            // One parse of TinyMCE tells which of those places it reads as raw text. A parse for each place took
            // time with the square of the number of elements. A token of letters and digits marks each place,
            // so no token changes how TinyMCE reads the markup.
            var placesInRaw = function (markup, places) {
                var mark = 'camaplace' + paragraph_mark + 'x', found = {}, marked = '', last = 0;
                if (!places.length) return found;
                for (var p = 0; p < places.length; p++) {
                    marked += markup.slice(last, places[p].at) + mark + p + 'x';
                    last = places[p].at;
                }
                marked += markup.slice(last);
                var tokens = new RegExp(mark + '([0-9]+)x', 'g');
                try {
                    new tinymce.html.SaxParser({
                        validate: false,
                        text: function (value, isRaw) {
                            var token;
                            if (!isRaw) return;
                            tokens.lastIndex = 0;
                            while ((token = tokens.exec(value))) found[token[1]] = true;
                        }
                    }, editor.schema).parse(marked);
                } catch (error) { return {}; }
                return found;
            };
            var keptInForeign = function (markup, raw) {
                if (!raw.root || !editor.schema.isValid(raw.root) || !raw.end || !raw.end.length) return false;
                var first = new RegExp('</' + raw.name + '[^>]*>', 'ig');
                first.lastIndex = raw.text;
                var found = first.exec(markup);
                return !!found && found.index === raw.end.index;
            };
            var withoutDropped = function (markup) {
                var search = scriptsOf(markup), texts = search.texts, out = '', from = 0, places = [], t;
                for (t = 0; t < texts.length; t++) {
                    if (!texts[t].end && (search.stopped || search.plainAt)) continue;
                    if (!keepsAsHtml(editor.schema, texts[t].name) && !keptInForeign(markup, texts[t])) places.push(texts[t]);
                }
                var inRaw = placesInRaw(markup, places);
                for (t = 0; t < places.length; t++) {
                    var raw = places[t];
                    if (raw.at < from || inRaw[t]) continue;
                    out += markup.slice(from, raw.at);
                    from = raw.end ? raw.end.index + raw.end.length : markup.length;
                }
                return out + markup.slice(from);
            };
            // TinyMCE adds a marker for the caret to the end of an insert. It reads the content of some
            // elements as text, such as textarea and noscript. When the insert ends in such an element with no
            // end tag, the marker became text of that element, and a save stored it. So the insert gets the
            // missing end tag first. A probe tag at the end of the insert finds such an element: TinyMCE then
            // reads the probe tag as raw text.
            //
            // Content can also end in a script element, a comment or a CDATA section of an svg or math element.
            // It then gets the ends that a browser reads (scriptsOf).
            //
            // The listener below gives this function the event. For a trusted role, markup that goes in at the
            // selection gets the elements around the caret (caretContext). An open comment has no letter after
            // "<", so such markup needs only a "<". An editor has no schema before TinyMCE makes its document,
            // and it then reads no content.
            var endOpenParts = function (e) {
                if (typeof e.content !== 'string' || !editor.schema || !(caretContext ? /</ : /<[a-z]/i).test(e.content)) return;
                // TinyMCE writes content with the raw format into the document as it is.
                if (!e.selection && e.format === 'raw') return;
                e.content = plainAsPre(e.content);
                if (trusted) e.content = endsIgnoredText(e.content);
                else if (e.selection && !e.set) e.content = withoutDropped(e.content);
                // Only an insert reads the caret text. TinyMCE also sets content at the selection (set), and the text
                // "{$caret}" is content there.
                var scripts = scriptsOf(e.content), caret = e.selection && !e.set ? e.content.indexOf('{$caret}') : -1;
                // The text "{$caret}" tells TinyMCE where to put its marker. TinyMCE can put no marker in a script
                // element of svg or MathML with no end. It can put none in an open comment or section, or in raw
                // text (readsRaw). So that text leaves the markup there (ends), and the marker goes after the insert.
                var ends = (scripts.inScript && caret >= scripts.scriptText) || ((trusted || scripts.inScript) && scripts.part && caret > scripts.partAt);
                // The marker is a span element, and a span start tag ends an element of svg or MathML that holds
                // no HTML. So the caret text also leaves such an element when the content gets an end.
                var gets = scripts.inScript || (trusted && (scripts.part || scripts.rawText));
                if (caret >= 0 && !ends && gets) ends = scriptsOf(e.content.slice(0, caret)).foreign;
                // A browser drops a tag that the content ends in, and reads "</" at the end as text (tail). In a script
                // element of svg or MathML, a browser reads the added ends as a part of that tag. So the tail leaves
                // the content of such an element first, and "</" becomes "&lt;/". A plaintext start tag leaves it too,
                // with the text after it: no tag ends a plaintext element. The search reads the markup after a tag
                // with an open value as TinyMCE reads it, and a tag there can end the script. So the test is the
                // script that was open at the tail.
                //
                // For a trusted role, the tail also leaves all other content of an svg or math element, as a browser
                // drops it. A plaintext start tag stays there: its text is content.
                var cutsTail = function (found) {
                    if (!found.tail) return false;
                    return (found.tailScript >= 0 && found.tail[0] >= found.tailScript) || (trusted && found.tailIn && !found.tailPlain);
                };
                // A tag with no end can stay in the content of a trusted role. One example is a plaintext start tag.
                // Another is a tag after an svg or math element that a tag such as "<b>" ended.
                // - For a browser, the marker of TinyMCE can go into that tag. A browser reads the markup of a trusted
                //   role first. So for that role, the caret text then stays in raw text of TinyMCE that holds that tag,
                //   and the insert gets no end tag. That raw text goes up to the end, or no end tag of its own ends
                //   its element (endsWithNoEndTag). It is markup of svg or MathML for a browser.
                // - In the text of a script that a template element ignored, the caret text leaves: the insert gets
                //   that text before it.
                var bared = e.content.replace('{$caret}', ''), left = false;
                var tagStays = trusted && caret >= 0 && !!scripts.tail && caret < scripts.tail[0] && !scripts.ignored && !cutsTail(scripts);
                tagStays = tagStays && (readsRaw(bared, caret, true) || (readsRaw(bared, caret) && endsWithNoEndTag(bared, caret)));
                tagStays = tagStays && !!scriptsOf(bared.slice(0, caret)).foreign;
                if (caret >= 0 && (ends || (!tagStays && readsRaw(bared, caret)))) {
                    scripts = scriptsOf(e.content = e.content.replace('{$caret}', ''));
                    caret = -1;
                    left = trusted && !scripts.ignored;
                }
                // With no caret text, TinyMCE puts its marker after the insert. A tag with no end there took that
                // marker, and the editor of a trusted role stored U+200B or the text of that tag. A browser drops
                // such a tag. So it leaves the insert of that role when the caret text left (left). In the text of
                // a script that a template element ignored, the caret text goes before the insert (below).
                if (cutsTail(scripts) || (left && !!scripts.tail && !scripts.tailPlain)) {
                    // The caret text in that tail leaves with it.
                    if (caret >= scripts.tail[0]) caret = -1;
                    // For a role that is not trusted, TinyMCE keeps a noscript element of svg as an element of HTML. At
                    // a save, TinyMCE can write each character reference in its text as its character. A browser then
                    // reads "</" before a tag as the start of a comment. So for that role, "</" leaves the text of a
                    // noscript element. A save of a trusted role keeps that text as written (noscriptAsWritten).
                    var kept = !trusted && scripts.tail[1] && rawTextAtEnd(e.content.slice(0, scripts.tail[0])) === 'noscript' ? '' : scripts.tail[1];
                    scripts = scriptsOf(e.content = e.content.slice(0, scripts.tail[0]) + kept);
                }
                // In an svg or math element, the content can end in the text of an element of HTML, such as textarea
                // (rawText). That element gets its end tag before the other ends.
                for (var ended = 0; ended < 2 && scripts.rawText && (trusted || scripts.inScript); ended++) {
                    scripts = scriptsOf(e.content += '</' + scripts.rawText + '>');
                }
                // In an svg or math element, a browser reads a comment and a CDATA section, and a tag in them is
                // text. TinyMCE writes end tags after the content. So a comment or a section with no end gets its
                // end first (part), where TinyMCE reads its start as markup (readsToEnd). A CDATA section of a
                // trusted role gets its end at each place. The editor of that role writes the text of the section
                // with character references, so that text holds no end tag.
                var part = (trusted && scripts.part === ']]>') || (scripts.part && readsToEnd(e.content, scripts.partAt)) ? scripts.part : '';
                // For a role that is not trusted, only content that ends in such a script element gets end tags.
                // TinyMCE reads the other content of that role with its own rules. TinyMCE can also read an element
                // around the script as raw text, such as a textarea element of svg. The content of that role then
                // gets no end tags: TinyMCE reads them as text.
                var adds = trusted || (scripts.inScript && !readsRaw(e.content, scripts.scriptAt));
                if (adds) {
                    // TinyMCE reads a comment with no "--", such as "<!x>" or "</3>", as text. So that comment gets
                    // "<!--" and "-->" in the place of its start and of the added ">". A browser reads the same text
                    // in both comments. A browser reads "<!doctype" as no comment, so that text keeps its form.
                    var open = part === '>' ? e.content.slice(scripts.partAt, scripts.partAt + 9) : '';
                    if (open && open.slice(0, 4) !== '<!--' && !/^<!doctype/i.test(open)) {
                        e.content = e.content.slice(0, scripts.partAt) + '<!--' + e.content.slice(scripts.partAt + 2) + '--';
                    }
                    e.content += part;
                    // A browser ignores the end tag of a script element of svg or MathML while an element of HTML is
                    // open in it. So the content also gets the end tags of the elements that are open in the script
                    // (ends). The end tag of a formatting element can end no element. A browser can keep an element
                    // of that name in its list of formatting elements that is not open. So the search reads the
                    // content again after each round, and the content gets the ends that are left.
                    for (var round = 0; round < 5 && scripts.inScript && scripts.ends; round++) {
                        e.content += scripts.ends;
                        if (scripts.open) break;
                        scripts = scriptsOf(e.content);
                    }
                }
                // A browser can ignore the end tag of a form element in the script, and each end tag after it (scriptsOf,
                // open). The search then gives only the ends before that one. The script element stays open, and the
                // marker of TinyMCE after the insert goes into the text of that element. So the caret text goes
                // before the insert. The same applies when the search still gives ends after those rounds.
                if (adds && scripts.inScript && (scripts.open || scripts.ends)) {
                    // Only an insert reads the caret text. TinyMCE also sets the markup that it made of the insert
                    // at the selection (set), and that markup has the marker.
                    if (e.selection && !e.set && caret < 0) e.content = '{$caret}' + e.content;
                    return;
                }
                var unclosed, given;
                // TinyMCE reads the content of a title, style or textarea element as raw text, also in an svg or math
                // element. A browser reads markup there. Content of a trusted role can end in such an element, with
                // elements open in it. TinyMCE then writes its own markup after the content, into those elements. So
                // they get their end tags. The search below, or TinyMCE, ends the element with raw text.
                if (trusted && !tagStays && !scripts.inScript && scripts.entries && scripts.entries.length) {
                    unclosed = rawTextAtEnd(e.content);
                    for (var holder = scripts.entries.length - 1; unclosed && holder >= 0; holder--) {
                        if (scripts.entries[holder].html || scripts.entries[holder].name !== unclosed) continue;
                        for (var inner = scripts.entries.length - 1; inner > holder; inner--) e.content += '</' + scripts.entries[inner].name + '>';
                        // The marker of TinyMCE ends an element of svg or MathML. The element with raw text is then
                        // an element of HTML for a browser, and the added end tags became its text. So the caret
                        // text leaves an element of svg or MathML here too.
                        if (holder < scripts.entries.length - 1 && caret >= 0 && scriptsOf(e.content.slice(0, caret)).foreign) {
                            e.content = e.content.replace('{$caret}', '');
                            caret = -1;
                        }
                        break;
                    }
                }
                if (!e.selection || tagStays) return;
                given = e.content;
                // After "<!--" and then "<script" in its text, a script element needs two end tags (scriptEnd). So
                // the search runs two times.
                for (var search = 0; search < 2; search++) {
                    unclosed = rawTextAtEnd(e.content);
                    if (unclosed === null) return;
                    if (!unclosed) break;
                    // A template element that ignores a script start tag also ignores a script end tag. The end
                    // tag of that template element ends the text of the script (scriptsOf, ignoredEnds). In an open
                    // comment or tag, a browser reads those end tags as text. The insert then gets no end, and the
                    // caret text goes before it, so TinyMCE puts no marker in the script.
                    var now = scriptsOf(e.content);
                    // With the caret text in the insert, TinyMCE adds no marker to its end. The insert then gets an end
                    // tag only where a browser reads it as that tag. A browser reads none after "</", or in the raw text
                    // of another element.
                    var model = caret >= 0 ? scriptsOf(e.content.replace('{$caret}', ''), true) : null;
                    if (model && (/<\/$/.test(e.content) || (model.openText && model.openText !== unclosed))) {
                        e.content = given;
                        return;
                    }
                    // The content of a role that is not trusted gets no end for an open comment, section or tag. In
                    // an element of svg or MathML, a browser reads an added end tag as a part of such a token. The
                    // element then stayed open for TinyMCE, which put its marker in that text. So such an insert
                    // stays as it came, and the caret text goes before it.
                    if (!trusted && unclosed !== 'script' && rawTextAtEnd(e.content + '</' + unclosed + '>') === unclosed) {
                        e.content = given;
                        if (!e.set && caret < 0) e.content = '{$caret}' + e.content;
                        return;
                    }
                    if (unclosed !== 'script' || !now.ignored) e.content += '</' + unclosed + '>';
                    else if (!scriptsOf(e.content + now.ignoredEnds).ignored) e.content += now.ignoredEnds;
                    else {
                        if (!e.set && caret < 0) e.content = '{$caret}' + e.content;
                        return;
                    }
                }
                // An added end tag can change how TinyMCE reads the place of the caret text. In raw text, that text
                // leaves the insert, as above. Where TinyMCE reads no tag, as in a comment or a CDATA section, the
                // insert stays as it came. So does an insert of a trusted role where a browser reads no tag: a
                // browser reads the markup of that role first.
                if (caret < 0 || e.content === given) return;
                var bare = e.content.replace('{$caret}', '');
                if (readsRaw(bare, caret)) e.content = bare;
                else if (!readsTag(bare, caret) || (trusted && scriptsOf(bare.slice(0, caret), true).cut)) e.content = given;
            };
            // TinyMCE puts its marker after the markup of an insert. That markup can end in a tag with no end,
            // such as '<a b="'. TinyMCE then read the marker as attributes of that tag, and a save stored U+200B. A
            // content load stores such a tag as text. So the "<" of that tag becomes "&lt;" in an insert too.
            // - A probe tag after the markup tells if TinyMCE reads a tag there (readsProbeTag). TinyMCE ends a
            //   tag at a ">" in a value with no second quote. So its tag with no end can start later than that
            //   of a browser. The step goes back from the last "<" until TinyMCE reads the probe tag.
            // - A browser must read that tag with no end too, or read it in a comment with no end (scriptsOf,
            //   tail and cut). TinyMCE reads such a comment as text, and then the tag. Raw text stays as it is.
            // - TinyMCE puts its marker in the place of the caret text, when the insert has that text. The probe
            //   tag then stands there, and only a tag before that place changes.
            // - In raw text of TinyMCE, such as the text of a script element, the insert stays as it is (readsRaw).
            var caretProbe = '<wbr data-cama-probe="' + paragraph_mark + '">';
            var readsProbeTag = function (markup) {
                var read = false;
                try {
                    new tinymce.html.SaxParser({
                        validate: false,
                        start: function (name, attributes) {
                            if (name === 'wbr' && attributes.map && attributes.map['data-cama-probe'] === paragraph_mark) read = true;
                        }
                    }, editor.schema).parse(markup);
                } catch (error) { return true; }
                return read;
            };
            // The names of the tags that TinyMCE reads in that markup, in their sequence.
            var tagNames = function (markup) {
                var names = [];
                try {
                    new tinymce.html.SaxParser({
                        validate: false,
                        start: function (name) { names.push('<' + name); },
                        end: function (name) { names.push('>' + name); }
                    }, editor.schema).parse(markup);
                } catch (error) { return null; }
                return names.join(' ');
            };
            var tagWithNoEndAsText = function (markup) {
                if (markup.indexOf('<') < 0) return markup;
                var caret = markup.indexOf('{$caret}'), bare = markup.replace('{$caret}', ''), place = caret < 0 ? bare.length : caret;
                // The place of the tag with no end that a browser reads in that markup, or -1. For markup that
                // ends in an open comment with no such tag, the place is 0, unless the caller asks for a tag only.
                var tailOf = function (text, tagOnly) {
                    var kept = scriptSearch, found = scriptsOf(text, true);
                    scriptSearch = kept;
                    return found.tail && !found.tailPlain && !found.tail[1] ? found.tail[0] : !tagOnly && found.cut && !found.tail ? 0 : -1;
                };
                // The markup can end in the end tag of its open raw text element with no ">", as in
                // "<textarea>x</textarea". A browser reads that tag as text, so no step below found it, and
                // TinyMCE put its marker into the element. So that tag gets its ">" and ends the element.
                var cutEnd = /<\/([a-z][^\t\n\f\r \/>]*)$/i.exec(bare.slice(0, place)), keptSearch = scriptSearch;
                var openText = cutEnd && scriptsOf(bare.slice(0, place), true).openText;
                scriptSearch = keptSearch;
                if (openText && openText === lowerCase(cutEnd[1])) {
                    bare = bare.slice(0, place) + '>' + bare.slice(place);
                    return caret < 0 ? bare : bare.slice(0, place + 1) + '{$caret}' + bare.slice(place + 1);
                }
                var first = tailOf(bare);
                if (first < 0 || first >= place || readsRaw(bare, place)) return markup;
                // That tag can be the end tag of the element whose raw text TinyMCE reads there, as in
                // "<textarea>x</textarea ". A browser drops that tag and ends the element. As text, the tag left
                // the element open for TinyMCE, which put its marker into it. So the element gets its end tag.
                var endName = /^<\/([a-z][^\t\n\f\r \/>]*)/i.exec(bare.slice(first, place));
                if (endName && rawTextAtEnd(bare.slice(0, first)) === lowerCase(endName[1])) {
                    bare = bare.slice(0, first) + '</' + lowerCase(endName[1]) + '>';
                    return caret < 0 ? bare : bare + '{$caret}';
                }
                var read = function (text, at) { return readsProbeTag(text.slice(0, at) + caretProbe + text.slice(at)); };
                for (var at = place, tries = 0; tries < 8 && !read(bare, place); tries++) {
                    at = bare.lastIndexOf('<', at - 1);
                    if (at < first) break;
                    if (!/^<\/?[a-z]/i.test(bare.slice(at, at + 3))) continue;
                    bare = bare.slice(0, at) + '&lt;' + bare.slice(at + 1);
                    place += 3;
                }
                // A value can hold many "<" characters, and a try for each one took too long. So after the
                // tries above, a search in two halves finds the tag. The "<" of each tag from a place on
                // becomes text. The search takes the last such place where TinyMCE reads the probe tag.
                if (!read(bare, place)) {
                    var starts = [], tagStart = /<(?=\/?[a-z])/gi, open;
                    tagStart.lastIndex = first;
                    while ((open = tagStart.exec(bare)) && open.index < place) starts.push(open.index);
                    var asText = function (from) {
                        return bare.replace(/<(?=\/?[a-z])/gi, function (lt, index) { return index >= starts[from] && index < place ? '&lt;' : lt; });
                    };
                    var low = 0, high = starts.length;
                    while (high - low > 1) {
                        var middle = (low + high) >> 1;
                        if (read(asText(middle), place + 3 * (starts.length - middle))) low = middle;
                        else high = middle;
                    }
                    if (starts.length) {
                        bare = asText(low);
                        place += 3 * (starts.length - low);
                    }
                }
                // A browser also reads a tag where "/" follows the name, as in '<a/b="', and TinyMCE reads text
                // there. The step that reads the tags of an insert follows the browser (carryNames), and that
                // tag took the marker. So the "<" of such a tag becomes text too. The tags that TinyMCE reads
                // must stay the same (tagNames), and raw text of TinyMCE stays as it is.
                // - Only a start tag changes. The start of a comment stays, else the markup in that comment
                //   became content.
                // - One case is different. TinyMCE can read no tag at all in markup that starts with an open
                //   comment, a "<!", a "<?" or a "</" with no name. A tag with no end in that token then took the
                //   marker. So the "<" of that token becomes text first, and the next turn finds the tag.
                for (var more = 0; more < 8 && read(bare, place); more++) {
                    var next = tailOf(bare, true), hidden = false;
                    if (next < 0 && tagNames(bare) === '') {
                        var source = bare + '>', token = browserTokens().exec(source);
                        hidden = !!token && token.index === 0 && !!token[1] && afterToken(source, token, false) > bare.length && tailOf('&lt;' + bare.slice(1), true) >= 0;
                    }
                    if (hidden) next = 0;
                    if (next < 0 || next >= place || !(hidden || /^<[a-z]/i.test(bare.slice(next, next + 2))) || readsRaw(bare, next)) break;
                    var without = bare.slice(0, next) + '&lt;' + bare.slice(next + 1);
                    if (tagNames(without) !== tagNames(bare)) break;
                    bare = without;
                    place += 3;
                }
                return caret < 0 ? bare : bare.slice(0, place) + '{$caret}' + bare.slice(place);
            };
            // TinyMCE puts its marker into a template element that is open at the end of an insert. The content
            // of a template element is no part of the document, so TinyMCE found no marker there, and a save
            // stored U+200B. So an insert that ends in an open template element gets the end tag of that element.
            // - The inert document reads the markup with a comment at its end. The comment is in the content of
            //   each template element that a browser leaves open (openAtEnd). A template element keeps a
            //   comment after each start tag, also after a col start tag.
            // - That document reads the content of a noscript element as markup. So each noscript element
            //   stays aside during the read (noscriptAside).
            // - TinyMCE puts its marker after the added end tags. In a table, it found no marker there. So an
            //   insert whose outer open template element is in a part of a table stays as it is.
            // - Markup that the inert document reads slowly stays as it is (slowToRead).
            // - TinyMCE removes a template element for a role that is not trusted, so only a trusted role gets
            //   that end tag.
            var probeComment = 'cama-probe-' + paragraph_mark, tablePart = /^(table|tbody|thead|tfoot|tr|colgroup)$/;
            var openAtEnd = function (markup) {
                var holder = inertDocument.createElement('template');
                // An open comment at the end of the markup took the probe comment. So the end of a comment
                // stands before the probe. With no open comment, a browser reads that end as text.
                holder.innerHTML = noscriptAside(markup, [], caretContext) + '--><!--' + probeComment + '-->';
                var nameOf = function (node, root) {
                    var parent = node.parentNode;
                    return parent && parent !== root && parent.nodeType === 1 ? parent.localName : '';
                };
                // The count of the template elements around the comment, and the name of the element that holds
                // the outer one.
                var find = function (root, count, outer) {
                    var comments = root.ownerDocument.createTreeWalker(root, 128, null, false), comment;
                    while ((comment = comments.nextNode())) {
                        if (comment.data === probeComment) return { templates: count, holder: outer };
                    }
                    for (var found = root.querySelectorAll('template'), t = 0; t < found.length; t++) {
                        if (found[t].namespaceURI !== htmlSpace) continue;
                        var inside = find(found[t].content, count + 1, count ? outer : nameOf(found[t], root));
                        if (inside) return inside;
                    }
                    return null;
                };
                return find(holder.content, 0, '');
            };
            var withTemplateEnds = function (markup) {
                if (!/<template/i.test(markup) || markup.indexOf('{$caret}') >= 0 || slowToRead(markup)) return markup;
                var open = openAtEnd(markup);
                if (!open || tablePart.test(open.holder)) return markup;
                for (var added = 0; added < open.templates; added++) markup += '</template>';
                return markup;
            };
            // True when the caret is in an element of svg or MathML that holds no HTML. The list has the start
            // tags of the elements around the caret.
            var caretInForeign = function (context) {
                if (!context) return false;
                var outer = caretContext;
                caretContext = context;
                try {
                    var spaces = namespaces(true);
                    opensAround(spaces);
                    return spaces.foreign();
                } finally { caretContext = outer; }
            };
            // A page draws no element of HTML in a text, tspan or textPath element of svg. It moves such an
            // element out of the svg element. So there, the editor of a trusted role stores a form of svg for some
            // elements of HTML:
            // - A formatting element becomes a tspan element with the attribute of its format (tspanAttribute).
            // - The content after a br element goes into a tspan element with x and dy attributes, which a page
            //   draws on a new line (linesIn).
            // - A p or div element is such a line too (blocksAsBreaks).
            // An element with no form goes after the outer svg element (htmlAfterForeign). A save does the same for
            // an element that a script or a key put into the document of the editor (formsInSvgText).
            var svgSpace = 'http://www.w3.org/2000/svg', holdsSvgText = /^(text|tspan|textPath)$/;
            var tspanAttribute = { b: ['font-weight', 'bold'], strong: ['font-weight', 'bold'], i: ['font-style', 'italic'], em: ['font-style', 'italic'],
                u: ['text-decoration', 'underline'], s: ['text-decoration', 'line-through'], strike: ['text-decoration', 'line-through'], span: null };
            // The outer text, tspan or textPath element of svg around that element, or null. An a element of svg
            // in such an element is a part of its text: a page draws the text of that link there.
            var svgTextPart = /^(text|tspan|textPath|a)$/;
            var outerSvgText = function (node) {
                for (var outer = null; node && nodeTypeOf(node) === 1 && spaceOfElement(node) === svgSpace && svgTextPart.test(localNameOf(node)); node = parentOf(node)) {
                    if (holdsSvgText.test(localNameOf(node))) outer = node;
                }
                return outer;
            };
            var inSvgText = function (node) { return !!outerSvgText(node); };
            // True when a formatting element of HTML has a form in the text of svg, with each element in it. The
            // format commands use this rule (formatsAsTspan). An a element in it counts when each element in that
            // link has a form: the link becomes an a element of svg (linksAsSvg).
            var linkHasForm = function (link) {
                for (var kids = childrenOf(link), k = 0; k < kids.length; k++) {
                    if (nodeTypeOf(kids[k]) !== 1 || spaceOfElement(kids[k]) !== htmlSpace || localNameOf(kids[k]) === 'br') continue;
                    if (!hasTspanForm(kids[k])) return false;
                }
                return true;
            };
            var hasTspanForm = function (element) {
                if (spaceOfElement(element) !== htmlSpace || !hasOwn(tspanAttribute, localNameOf(element))) return false;
                for (var kids = childrenOf(element), k = 0; k < kids.length; k++) {
                    if (nodeTypeOf(kids[k]) !== 1 || spaceOfElement(kids[k]) !== htmlSpace || localNameOf(kids[k]) === 'br') continue;
                    if (localNameOf(kids[k]) === 'a' ? !linkHasForm(kids[k]) : !hasTspanForm(kids[k])) return false;
                }
                return true;
            };
            // Puts a tspan element of svg in the place of that element, with its attributes and its child nodes.
            // The list gets each pair of an element and its tspan element. A browser reads an attribute name that
            // setAttribute refuses, such as "=x". So the attribute nodes move to the tspan element.
            var toTspan = function (element, pairs) {
                var name = localNameOf(element), tspan = element.ownerDocument.createElementNS(svgSpace, 'tspan'), given = [].slice.call(attributesIn(element)), k;
                for (k = 0; k < given.length; k++) tspan.setAttributeNode(Element.prototype.removeAttributeNode.call(element, given[k]));
                if (tspanAttribute[name] && !tspan.hasAttribute(tspanAttribute[name][0])) tspan.setAttribute(tspanAttribute[name][0], tspanAttribute[name][1]);
                while (element.firstChild) Node.prototype.appendChild.call(tspan, element.firstChild);
                Node.prototype.replaceChild.call(parentOf(element), tspan, element);
                if (pairs) pairs.push([element, tspan]);
                for (var kids = [].slice.call(childrenOf(tspan)), c = 0; c < kids.length; c++) {
                    if (nodeTypeOf(kids[c]) === 1 && spaceOfElement(kids[c]) === htmlSpace && hasOwn(tspanAttribute, localNameOf(kids[c]))) toTspan(kids[c], pairs);
                }
                return tspan;
            };
            // A br element of HTML starts a new line in the text of svg. The content after it goes into a tspan
            // element with x and dy attributes. That content ends at the next br element or at the end of its parent.
            // - A br element at the end of an element in the text starts its line after that element (breaksAfter).
            // - The tspan element of a line keeps the attributes of its br element.
            // - A br element with no content after it goes: an empty tspan element moves no text.
            // - With keepLast, the last br element stays when no content is after it (breaksInDocument).
            // - A br element with a data-mce-bogus attribute is one of TinyMCE, and it stays.
            var isBreak = function (node) { return nodeTypeOf(node) === 1 && spaceOfElement(node) === htmlSpace && localNameOf(node) === 'br' && !node.getAttribute('data-mce-bogus'); };
            // The attributes of an element of content. A mark of the editor is no part of them.
            var editorMarkName = /^data-cama-(paragraph|block|root|rest|lf)$|^data-mce-/;
            var contentAttributes = function (element) {
                for (var given = attributesIn(element), kept = [], g = 0; g < given.length; g++) if (!editorMarkName.test(given[g].name)) kept.push(given[g]);
                return kept;
            };
            // The first value of the x attribute of a text, tspan or textPath element, else the given value.
            var xOf = function (element, x) {
                var own = holdsSvgText.test(localNameOf(element)) ? (element.getAttribute('x') || '').replace(/^[\s,]+/, '') : '';
                return own ? own.split(/[\s,]+/)[0] : x;
            };
            var breaksAfter = function (parent) {
                for (var kids = [].slice.call(childrenOf(parent)), k = 0; k < kids.length; k++) {
                    if (nodeTypeOf(kids[k]) !== 1 || spaceOfElement(kids[k]) !== svgSpace || !svgTextPart.test(localNameOf(kids[k]))) continue;
                    breaksAfter(kids[k]);
                    while (kids[k].lastChild && isBreak(kids[k].lastChild)) Node.prototype.insertBefore.call(parent, kids[k].lastChild, nextOf(kids[k]));
                }
            };
            // The editor holds a CDATA section of svg as a comment with a mark (sectionMark), and a page shows the
            // text of that section. So such a comment with text counts as text: it is content of a line, and a
            // block after it starts a new line.
            var sectionShows = function (value) {
                var mark = 'cama-section-' + paragraph_mark + ':';
                return value.indexOf(mark) === 0 && /[^\t\n\f\r ]/.test(value.slice(mark.length + 7, -2));
            };
            var holdsSection = function (node) {
                for (var child = node.firstChild; child; child = child.nextSibling) {
                    if ((nodeTypeOf(child) === 8 && sectionShows(child.data)) || holdsSection(child)) return true;
                }
                return false;
            };
            var linesIn = function (parent, x, keepLast, nested) {
                if (!nested) breaksAfter(parent);
                var kids = [].slice.call(childrenOf(parent)), k;
                for (k = 0; k < kids.length; k++) {
                    if (nodeTypeOf(kids[k]) !== 1 || spaceOfElement(kids[k]) !== svgSpace || !svgTextPart.test(localNameOf(kids[k]))) continue;
                    linesIn(kids[k], xOf(kids[k], x), false, true);
                }
                for (k = 0; k < kids.length; k++) {
                    if (!isBreak(kids[k]) || parentOf(kids[k]) !== parent) continue;
                    var line = parent.ownerDocument.createElementNS(svgSpace, 'tspan'), given = contentAttributes(kids[k]), next;
                    for (var g = 0; g < given.length; g++) line.setAttributeNode(given[g].cloneNode());
                    line.setAttribute('x', x);
                    line.setAttribute('dy', '1.2em');
                    while ((next = nextOf(kids[k])) && !isBreak(next)) Node.prototype.appendChild.call(line, next);
                    if (/[^\t\n\f\r ]/.test(line.textContent) || line.firstElementChild || holdsSection(line)) Node.prototype.replaceChild.call(parent, line, kids[k]);
                    else if (keepLast && !next) while (line.lastChild) Node.prototype.insertBefore.call(parent, line.lastChild, nextOf(kids[k]));
                    else {
                        while (line.firstChild) Node.prototype.insertBefore.call(parent, line.firstChild, kids[k]);
                        Node.prototype.removeChild.call(parent, kids[k]);
                    }
                }
            };
            // The x value of a new line. It is that of the nearest text, tspan or textPath element around that node
            // that has an x attribute, else 0. An element around the text element gives no value: the first line
            // does not start at the x of an svg or g element. An element of HTML in the text gives none either.
            var lineStart = function (node) {
                if (nodeTypeOf(node) !== 1) node = parentOf(node);
                for (; node && nodeTypeOf(node) === 1 && node !== editor.getBody(); node = parentOf(node)) {
                    if (spaceOfElement(node) !== svgSpace) continue;
                    if (!svgTextPart.test(localNameOf(node))) break;
                    var x = xOf(node, null);
                    if (x !== null) return x;
                }
                return '0';
            };
            // True when an element of HTML keeps a form in the text of svg (keepsForm): a formatting element, or a
            // p, div or br element. An element in it must keep a form too, or must hold no text. An element with no
            // form and no text goes, and the content around it stays (leavesOf). An example is an img element.
            var blockInSvgText = /^(p|div)$/, showsText = /[^\t\n\f\r \u200B\uFEFF]/;
            var ofHtml = function (node) { return nodeTypeOf(node) === 1 && spaceOfElement(node) === htmlSpace; };
            var formOrBlock = function (name) { return hasOwn(tspanAttribute, name) || blockInSvgText.test(name); };
            var keepsForm = function (element) {
                var name = localNameOf(element);
                if (name === 'br') return true;
                if (!formOrBlock(name)) return false;
                for (var kids = childrenOf(element), k = 0; k < kids.length; k++) {
                    if (!ofHtml(kids[k])) continue;
                    var kid = localNameOf(kids[k]);
                    if (formOrBlock(kid) || kid === 'br' ? !keepsForm(kids[k]) : showsText.test(kids[k].textContent)) return false;
                }
                return true;
            };
            // Takes each element with no form out of that element, into the list.
            var leavesOf = function (element, out) {
                for (var kids = [].slice.call(childrenOf(element)), k = 0; k < kids.length; k++) {
                    if (!ofHtml(kids[k]) || localNameOf(kids[k]) === 'br') continue;
                    if (formOrBlock(localNameOf(kids[k]))) leavesOf(kids[k], out);
                    else { Node.prototype.removeChild.call(element, kids[k]); out.push(kids[k]); }
                }
            };
            // A br element goes in the place of the start tag and of the end tag of a p or div element. The start
            // tag gets none when no text is before it: the first line needs no break. The value "shown" tells
            // if text is before the next child, and it starts with the answer for the caret. A comment is no
            // text.
            // The content of a p or div element with attributes goes into a span element with those attributes.
            // That element becomes a tspan element, so the attributes stay.
            var blocksAsBreaks = function (parent, shown) {
                for (var kid = parent.firstChild, next; kid; kid = next) {
                    next = nextOf(kid);
                    var name = ofHtml(kid) ? localNameOf(kid) : '';
                    if (blockInSvgText.test(name)) {
                        var made = parent.ownerDocument, end = made.createElement('br'), own = contentAttributes(kid);
                        if (own.length) {
                            var wrap = made.createElement('span');
                            for (var a = 0; a < own.length; a++) wrap.setAttributeNode(own[a].cloneNode());
                            while (kid.firstChild) Node.prototype.appendChild.call(wrap, kid.firstChild);
                            Node.prototype.appendChild.call(kid, wrap);
                        }
                        var first = kid.firstChild;
                        if (shown) Node.prototype.insertBefore.call(parent, made.createElement('br'), kid);
                        while (kid.firstChild) Node.prototype.insertBefore.call(parent, kid.firstChild, kid);
                        Node.prototype.replaceChild.call(parent, end, kid);
                        next = first || end;
                        continue;
                    }
                    if (hasOwn(tspanAttribute, name)) blocksAsBreaks(kid, shown);
                    if (!shown) shown = nodeTypeOf(kid) === 8 ? sectionShows(kid.data) : showsText.test(kid.textContent) || holdsSection(kid);
                }
            };
            // True when text is before the caret in the outer svg text element around it.
            var shownBeforeCaret = function () {
                var rng = editor.selection.getRng(), top = outerSvgText(nodeTypeOf(rng.startContainer) === 3 ? parentOf(rng.startContainer) : rng.startContainer);
                if (!top) return false;
                var before = editor.getDoc().createRange();
                before.setStart(top, 0);
                before.setEnd(rng.startContainer, rng.startOffset);
                return showsText.test(before.toString()) || holdsSection(before.cloneContents());
            };
            // The content after the last br element of an insert can be after the caret, in the document. So that
            // element goes in as it is, and this step makes its line after the insert. The caret stays before the
            // node that was after it.
            var breaksInDocument = function () {
                var body = editor.getBody(), found = body ? Element.prototype.querySelectorAll.call(body, 'br') : [], holders = [], n;
                for (n = 0; n < found.length; n++) {
                    var holder = parentOf(found[n]);
                    if (!isBreak(found[n]) || !holder || nodeTypeOf(holder) !== 1 || spaceOfElement(holder) !== svgSpace) continue;
                    // A br element at the end of an element starts its line after that element. So the outer
                    // svg text element gets the lines.
                    holder = outerSvgText(holder);
                    if (holder && holders.indexOf(holder) < 0) holders.push(holder);
                }
                if (!holders.length) return;
                var rng = editor.selection.getRng(), node = rng.startContainer, offset = rng.startOffset;
                var at = nodeTypeOf(node) === 1 ? childrenOf(node)[offset] || null : null, last = nodeTypeOf(node) === 1 && offset ? childrenOf(node)[offset - 1] : null;
                for (n = 0; n < holders.length; n++) if (body.contains(holders[n])) linesIn(holders[n], lineStart(holders[n]));
                var kept = editor.dom.createRng();
                try {
                    if (nodeTypeOf(node) !== 1) kept.setStart(node, offset);
                    else if (at && body.contains(at)) kept.setStartBefore(at);
                    else if (last && body.contains(last)) kept.setStartAfter(last);
                    else kept.setStart(node, childrenOf(node).length);
                    kept.collapse(true);
                    editor.selection.setRng(kept);
                } catch (error) { /* The range of TinyMCE stays. */ }
            };
            // The formatting elements of HTML in the svg text elements of the document, which have a tspan form.
            var htmlFormats = function () {
                var body = editor.getBody(), found = body ? Element.prototype.querySelectorAll.call(body, 'b, strong, i, em, u, s, strike, span') : [], todo = [], n;
                for (n = 0; n < found.length; n++) {
                    var holder = parentOf(found[n]);
                    if (spaceOfElement(found[n]) !== htmlSpace || !holder || nodeTypeOf(holder) !== 1 || !inSvgText(holder)) continue;
                    if (found[n].getAttribute('data-mce-type') || found[n].getAttribute('data-mce-bogus') || !hasTspanForm(found[n])) continue;
                    todo.push(found[n]);
                }
                return todo;
            };
            // svg draws the fill of a text, and not its CSS colour. So the colour of the Text color command
            // goes into the fill property of its tspan element.
            // - TinyMCE compares the colour of the command with the style of an element as text. A browser
            //   reads each colour of a style in one form, such as rgb(255, 0, 0). So the format entry gives
            //   the colour in that form (fillAsRead).
            // - An element that had its colour before the command keeps it as written (coloursOf).
            var fillAsRead = function (value) {
                var probe = document.createElement('span');
                probe.style.fill = value || '';
                return probe.style.fill;
            };
            var coloursOf = function (elements) {
                return tinymce.map(elements, function (element) { return [element, element.style.color]; });
            };
            // The link button of TinyMCE puts an a element of HTML into an svg text element. A browser draws no
            // such element there, and a colour or a format on the linked words stayed in an element of HTML too.
            // This step puts an a element of svg in the place of each such link, and keeps the selection. The
            // new element gets the attributes and the child nodes of the link. The step returns true when it
            // changed a link.
            var linksAsSvg = function () {
                var body = editor.getBody(), found = body ? [].slice.call(Element.prototype.querySelectorAll.call(body, 'a')) : [], changed = false;
                var rng = editor.selection.getRng(), ends = [rng.startContainer, rng.startOffset, rng.endContainer, rng.endOffset];
                tinymce.each(found, function (link) {
                    var holder = parentOf(link);
                    if (spaceOfElement(link) !== htmlSpace || !holder || nodeTypeOf(holder) !== 1 || !inSvgText(holder)) return;
                    var made = link.ownerDocument.createElementNS(svgSpace, 'a'), given = [].slice.call(attributesIn(link)), k;
                    for (k = 0; k < given.length; k++) made.setAttributeNode(Element.prototype.removeAttributeNode.call(link, given[k]));
                    while (link.firstChild) Node.prototype.appendChild.call(made, link.firstChild);
                    Node.prototype.replaceChild.call(holder, made, link);
                    if (ends[0] === link) ends[0] = made;
                    if (ends[2] === link) ends[2] = made;
                    changed = true;
                });
                if (!changed) return false;
                var kept = editor.dom.createRng();
                try {
                    kept.setStart(ends[0], ends[1]);
                    kept.setEnd(ends[2], ends[3]);
                    editor.selection.setRng(kept);
                } catch (error) { /* The range of TinyMCE stays. */ }
                return true;
            };
            // A format command can also put its formatting element into another element of svg or MathML that
            // holds no HTML. Select all and Bold does that around the title element of an icon. A page ends the
            // svg element at the tag of such an element, so the next load emptied the svg element. This step
            // takes each such formatting element away, and its content stays. It keeps the selection.
            var formatsOutOfForeign = function () {
                var body = editor.getBody(), found = body ? Element.prototype.querySelectorAll.call(body, 'b, strong, i, em, u, s, strike, span') : [], stray = [], n;
                for (n = 0; n < found.length; n++) {
                    var holder = parentOf(found[n]);
                    if (spaceOfElement(found[n]) !== htmlSpace || found[n].getAttribute('data-mce-type') || found[n].getAttribute('data-mce-bogus')) continue;
                    if (!holder || nodeTypeOf(holder) !== 1 || spaceOfElement(holder) === htmlSpace || inSvgText(holder)) continue;
                    var name = lowerCase(localNameOf(holder));
                    if (spaceOfElement(holder) === svgSpace ? svgHoldsHtml.test(name) : mathHoldsHtml.test(name) || name === 'annotation-xml') continue;
                    stray.push(found[n]);
                }
                if (!stray.length) return;
                var rng = editor.selection.getRng(), ends = [rng.startContainer, rng.startOffset, rng.endContainer, rng.endOffset];
                for (n = 0; n < stray.length; n++) {
                    var around = parentOf(stray[n]), at = [].indexOf.call(childrenOf(around), stray[n]), count = childrenOf(stray[n]).length;
                    for (var e = 0; e < 4; e += 2) {
                        if (ends[e] === stray[n]) { ends[e] = around; ends[e + 1] += at; }
                        else if (ends[e] === around && ends[e + 1] > at) ends[e + 1] += count - 1;
                    }
                    while (stray[n].firstChild) Node.prototype.insertBefore.call(around, stray[n].firstChild, stray[n]);
                    Node.prototype.removeChild.call(around, stray[n]);
                }
                var kept = editor.dom.createRng();
                try {
                    kept.setStart(ends[0], ends[1]);
                    kept.setEnd(ends[2], ends[3]);
                    editor.selection.setRng(kept);
                } catch (error) { /* The range of TinyMCE stays. */ }
            };
            // A format command of TinyMCE puts a formatting element of HTML into an svg text element. This step
            // puts a tspan element in its place, and keeps the selection. After a Text color command, it gets
            // the colours before the command.
            var formatsAsTspan = function (colours) {
                var todo = htmlFormats(), n;
                if (!todo.length) return;
                var rng = editor.selection.getRng(), ends = [rng.startContainer, rng.startOffset, rng.endContainer, rng.endOffset], pairs = [];
                for (n = 0; n < todo.length; n++) toTspan(todo[n], pairs);
                for (n = 0; colours && n < pairs.length; n++) {
                    var colour = pairs[n][1].style.color, old = null;
                    for (var c = 0; c < colours.length; c++) if (colours[c][0] === pairs[n][0]) old = colours[c][1];
                    if (!colour || old === colour) continue;
                    editor.dom.setStyle(pairs[n][1], 'fill', colour);
                    editor.dom.setStyle(pairs[n][1], 'color', '');
                }
                for (n = 0; n < pairs.length; n++) {
                    if (ends[0] === pairs[n][0]) ends[0] = pairs[n][1];
                    if (ends[2] === pairs[n][0]) ends[2] = pairs[n][1];
                }
                // TinyMCE merges its span element with a span element around it, but not with a tspan element.
                // So each new colour, size or font put one more tspan element around the text.
                // - A tspan element that holds only the new one loses the styles that the new one sets.
                // - Such an element with no attribute left goes, and the new element takes its place.
                var holdsOnly = function (holder, child) {
                    for (var kids = childrenOf(holder), k = 0; k < kids.length; k++) {
                        if (kids[k] !== child && !(nodeTypeOf(kids[k]) === 3 && !kids[k].data.replace(/\uFEFF/g, ''))) return false;
                    }
                    return true;
                };
                var oneStyle = function (name) { return /^(fill|color|background-color|font-size|font-family)$/.test(name); };
                for (n = 0; n < pairs.length; n++) {
                    var inner = pairs[n][1], up = parentOf(inner), styles = [].slice.call(inner.style).filter(oneStyle), above;
                    while (styles.length && up && spaceOfElement(up) === svgSpace && localNameOf(up) === 'tspan' && holdsOnly(up, inner)) {
                        for (var q = 0; q < styles.length; q++) editor.dom.setStyle(up, styles[q], '');
                        if (!up.getAttribute('style')) {
                            up.removeAttribute('style');
                            up.removeAttribute('data-mce-style');
                        }
                        above = parentOf(up);
                        if (contentAttributes(up).length) inner = up;
                        else {
                            if (ends[0] === up) { ends[0] = inner; ends[1] = 0; }
                            if (ends[2] === up) { ends[2] = inner; ends[3] = childrenOf(inner).length; }
                            while (up.firstChild) Node.prototype.insertBefore.call(above, up.firstChild, up);
                            Node.prototype.removeChild.call(above, up);
                        }
                        up = above;
                    }
                }
                var kept = editor.dom.createRng();
                try {
                    kept.setStart(ends[0], ends[1]);
                    kept.setEnd(ends[2], ends[3]);
                    editor.selection.setRng(kept);
                } catch (error) { /* The range of TinyMCE stays. */ }
            };
            editor.on('init', function () {
                if (!trusted || !editor.formatter) return;
                // TinyMCE puts a format only into an element whose child rule permits it. The schema has no
                // child rule for a tspan element before the editor parses one.
                if (!editor.schema.children.tspan) editor.schema.children.tspan = tinymce.extend({}, editor.schema.children.span);
                // With these formats, a button shows the format of a tspan element, and takes it away. A tspan
                // element can hold its format in an attribute or in its style attribute.
                var add = function (name, format) { var list = editor.formatter.get(name); if (list) list.push(format); };
                add('bold', { inline: 'tspan', attributes: { 'font-weight': 'bold' } });
                add('bold', { inline: 'tspan', styles: { fontWeight: 'bold' } });
                add('italic', { inline: 'tspan', attributes: { 'font-style': 'italic' } });
                add('italic', { inline: 'tspan', styles: { fontStyle: 'italic' } });
                add('underline', { inline: 'tspan', attributes: { 'text-decoration': 'underline' } });
                add('underline', { inline: 'tspan', styles: { textDecoration: 'underline' } });
                add('strikethrough', { inline: 'tspan', attributes: { 'text-decoration': 'line-through' } });
                add('strikethrough', { inline: 'tspan', styles: { textDecoration: 'line-through' } });
                // The colour buttons and the Clear formatting command name the span element, so a tspan element
                // gets an entry too. TinyMCE gives an entry that a plugin adds no default value, so each entry
                // sets its own. The entry for Clear formatting stands before the entry for each element ("*"),
                // which splits no element. The entry of the text colour names the fill property, which the step
                // after the command writes (formatsAsTspan).
                add('forecolor', { inline: 'tspan', styles: { fill: function (vars) { return fillAsRead(vars && vars.value); } }, links: true, remove_similar: true });
                add('hilitecolor', { inline: 'tspan', styles: { backgroundColor: '%value' }, links: true, remove_similar: true });
                var clear = editor.formatter.get('removeformat') || [], star = clear.length;
                tinymce.each(clear, function (entry, index) { if (entry.selector === '*' && index < star) star = index; });
                clear.splice(star, 0, { selector: 'tspan', attributes: ['font-weight', 'font-style', 'text-decoration', 'style', 'class'], remove: 'empty', split: true, expand: false, deep: true });
                tinymce.each(['apply', 'toggle', 'remove'], function (method) {
                    var original = editor.formatter[method];
                    editor.formatter[method] = function (name) {
                        var marked = markPositions(), result, colours = name === 'forecolor' ? coloursOf(htmlFormats()) : null;
                        try { result = original.apply(this, arguments); } finally { if (marked) onePosition(); }
                        // At a collapsed caret, TinyMCE holds the format in its caret element, and markup that
                        // goes in there takes the style of that element. So its colour becomes a fill too.
                        var caretBox = name === 'forecolor' && editor.getBody().querySelector('#_mce_caret');
                        if (caretBox && inSvgText(parentOf(caretBox))) {
                            tinymce.each([].slice.call(caretBox.querySelectorAll('span')), function (element) {
                                if (!element.style.color) return;
                                editor.dom.setStyle(element, 'fill', element.style.color);
                                editor.dom.setStyle(element, 'color', '');
                            });
                        }
                        formatsAsTspan(colours);
                        // A formatting element in a link of HTML gets its form only after that link is a link of
                        // svg. So the step for the formats runs again.
                        if (linksAsSvg()) formatsAsTspan(colours);
                        formatsOutOfForeign();
                        return result;
                    };
                });
            });
            // TinyMCE splits a tspan element when a format leaves a part of it, and each part gets a copy of its
            // attributes. A page draws each part at the position of its x, y, dx and dy attributes. So the parts
            // after the first one lose the attributes of the position.
            // - Before a format command, each tspan element with such an attribute gets a number in a mark.
            //   The parts of one element have the same number.
            // - A part with no attribute left goes, and its content stays.
            // - A command that runs during another command reads the marks of the outer command.
            // - The rotate attribute turns each character, so each part keeps it.
            // - A page gives the text of an element the length of its textLength attribute. No part of a split
            //   element holds that text, so each part loses that attribute and the lengthAdjust attribute.
            var positionNames = ['x', 'y', 'dx', 'dy'], lengthNames = ['textLength', 'lengthAdjust'];
            var positionMark = 'data-cama-position-' + paragraph_mark, positionsMarked = false;
            var markPositions = function () {
                var body = editor.getBody(), found = body && !positionsMarked ? Element.prototype.querySelectorAll.call(body, 'tspan') : [], count = 0;
                for (var n = 0, names = positionNames.concat(lengthNames); n < found.length; n++) {
                    if (spaceOfElement(found[n]) !== svgSpace) continue;
                    for (var p = 0; p < names.length; p++) {
                        if (!found[n].hasAttribute(names[p])) continue;
                        found[n].setAttribute(positionMark, String(count++));
                        break;
                    }
                }
                if (count) positionsMarked = true;
                return count > 0;
            };
            var onePosition = function () {
                var body = editor.getBody(), found = body ? Element.prototype.querySelectorAll.call(body, '[' + positionMark + ']') : [], seen = {}, bare = [], n, p;
                positionsMarked = false;
                for (n = 0; n < found.length; n++) {
                    var number = found[n].getAttribute(positionMark);
                    found[n].removeAttribute(positionMark);
                    if (!hasOwn(seen, number)) { seen[number] = [found[n]]; continue; }
                    seen[number].push(found[n]);
                    for (p = 0; p < positionNames.length; p++) found[n].removeAttribute(positionNames[p]);
                }
                for (var key in seen) {
                    if (!hasOwn(seen, key) || seen[key].length < 2) continue;
                    for (n = 0; n < seen[key].length; n++) {
                        for (p = 0; p < lengthNames.length; p++) seen[key][n].removeAttribute(lengthNames[p]);
                        if (!attributesIn(seen[key][n]).length && parentOf(seen[key][n])) bare.push(seen[key][n]);
                    }
                }
                if (!bare.length) return;
                // The selection stays on the content of a part that goes.
                var rng = editor.selection.getRng(), ends = [rng.startContainer, rng.startOffset, rng.endContainer, rng.endOffset];
                for (n = 0; n < bare.length; n++) {
                    var holder = parentOf(bare[n]), at = [].indexOf.call(childrenOf(holder), bare[n]), count = childrenOf(bare[n]).length;
                    for (var e = 0; e < 4; e += 2) {
                        if (ends[e] === bare[n]) { ends[e] = holder; ends[e + 1] += at; }
                        else if (ends[e] === holder && ends[e + 1] > at) ends[e + 1] += count - 1;
                    }
                    while (bare[n].firstChild) Node.prototype.insertBefore.call(holder, bare[n].firstChild, bare[n]);
                    Node.prototype.removeChild.call(holder, bare[n]);
                }
                var kept = editor.dom.createRng();
                try {
                    kept.setStart(ends[0], ends[1]);
                    kept.setEnd(ends[2], ends[3]);
                    editor.selection.setRng(kept);
                } catch (error) { /* The range of TinyMCE stays. */ }
            };
            // Deletes the selection with its range, and puts the caret at the start of the selection.
            // - The Delete command of a browser can remove more than the selection, such as the next paragraph
            //   or the space beside a double-clicked word. In some elements of svg, it removes nothing.
            // - The delete can leave the block at the end of the selection with no content. Such a block goes
            //   too, but a table cell stays.
            var deleteToStart = function () {
                var cut = editor.selection.getRng(), from = cut.startContainer, at = cut.startOffset;
                var end = editor.dom.getParent(cut.endContainer, editor.dom.isBlock), held = !!end && !editor.dom.isEmpty(end);
                cut.deleteContents();
                cut.setStart(from, at);
                cut.collapse(true);
                editor.selection.setRng(cut);
                while (held && end !== editor.getBody() && editor.dom.isBlock(end) && !/^t[dh]$/i.test(end.nodeName) && !end.contains(from) && editor.dom.isEmpty(end)) {
                    var up = end.parentNode;
                    editor.dom.remove(end);
                    end = up;
                }
            };
            // A page reads each element after one that it moves out of an svg or math element as an element of
            // HTML. It then reads the content of a script, style or textarea element as text, and of six more
            // elements. The inert read in the elements around the caret reads each later start tag with the
            // rules of svg or MathML. It reads that content as markup, so it cut such a text at a tag.
            //
            // This function gives the place of the start tag of the first such element whose text the two reads
            // give in different ways, or -1. From that place on, a page reads the markup with no element of svg
            // or MathML around it.
            // - That tag is at the top level of the inert read, after an element of HTML.
            // - Each such tag name of the markup gets an attribute with its number for that read. So the
            //   element tells the place of its tag. The attribute has no quote and no ">", so it changes no tag
            //   when it stands in a value, a comment or a text.
            // - An element with the same text in the two reads stays an element of svg or MathML, as before.
            //   After 20 such elements, the function gives the place of the next one with no second read.
            // - A title element is not in the list. svg has a title element, and it stays at the caret.
            var textOfHtml = /<(script|style|textarea|xmp|iframe|noembed|noframes|noscript|plaintext)(?=[\t\n\f\r \/>])/gi;
            var textName = /^(script|style|textarea|xmp|iframe|noembed|noframes|noscript|plaintext)$/, tailMark = 'data-cama-tail-' + paragraph_mark + '-';
            var htmlTextStart = function (markup, context) {
                var places = [], starts = [], added = 0;
                var marked = markup.replace(textOfHtml, function (tag, name, at) {
                    var mark = ' ' + tailMark + places.length;
                    places.push(at);
                    starts.push(at + added);
                    added += mark.length;
                    return tag + mark;
                });
                if (!places.length || slowToRead(markup)) return -1;
                var holder = inertDocument.createElement('template'), reader = inertDocument.createElement('div'), moved = false, compared = 0;
                holder.innerHTML = context.join('');
                for (var inner = holder.content; inner.lastChild; inner = inner.lastChild);
                inner.innerHTML = noscriptAside(marked, [], context);
                // True when the read of HTML gives another text for the element than the inert read gave.
                var readsOtherText = function (element, from) {
                    for (var child = element.firstChild; child; child = child.nextSibling) {
                        if (nodeTypeOf(child) !== 3 && nodeTypeOf(child) !== 4) return true;
                    }
                    reader.innerHTML = marked.slice(from);
                    var first = reader.firstChild;
                    return !first || nodeTypeOf(first) !== 1 || localNameOf(first) !== localNameOf(element) || first.textContent !== element.textContent;
                };
                for (var n = 0, nodes = childrenOf(inner); n < nodes.length; n++) {
                    var node = nodes[n];
                    if (nodeTypeOf(node) !== 1) continue;
                    if (spaceOfElement(node) === htmlSpace) { moved = true; continue; }
                    if (!moved || !textName.test(localNameOf(node))) continue;
                    for (var a = 0, number = -1; a < node.attributes.length && number < 0; a++) {
                        var name = node.attributes[a].name;
                        if (name.indexOf(tailMark) === 0) number = Number(name.slice(tailMark.length));
                    }
                    if (number < 0) return -1;
                    if (++compared > 20 || readsOtherText(node, starts[number])) return places[number];
                }
                return -1;
            };
            // Calls a step for the two parts of the markup (htmlTextStart). A page reads the first part in the
            // elements around the caret, and the second part after them. The step gets no element for the
            // second part.
            var inTwoParts = function (markup, context, step) {
                var tail = typeof markup === 'string' && caretInForeign(context) ? htmlTextStart(markup, context) : -1;
                return tail < 0 ? step(markup, context) : step(markup.slice(0, tail), context) + step(markup.slice(tail), null);
            };
            // Markup that goes in at a caret in an element of svg or MathML that holds no HTML. A page moves some
            // elements of HTML out of such an element, with the content after them. So such an element goes after
            // the outer svg or math element, and the caret goes with it.
            // - The inert document reads the markup in a copy of the elements around the caret. An element of HTML
            //   at the top level of that reading is one that a page moves out.
            // - From the first element that goes, each element of HTML, each text and each comment go too. An
            //   element of svg or MathML stays at the caret: after the svg element, a page reads it as HTML.
            // - From a later script, style or textarea element whose text a page reads in another way, all the
            //   markup goes as written (htmlTextStart).
            // - The part that stays goes in first, as an insert of its own.
            // - During an insert, TinyMCE sets its own marker at the selection. That markup stays as it is.
            // The function returns true when it set the content itself.
            var htmlAfterForeign = function (e) {
                if (typeof e.content !== 'string' || e.content.indexOf('id="mce_marker"') >= 0) return;
                var context = sidesOfCaret().context;
                if (!caretInForeign(context)) return;
                // TinyMCE deletes a selection after this event, and the caret can then be in another element. So
                // the selection goes first, with its range (deleteToStart).
                // - The start of the selection stays in its elements, so the elements around the caret stay
                //   the same.
                // - Markup that a script sets at the selection uses that range, so it goes in at that start too.
                // - Text with no tag gets this step too, else the Delete command of TinyMCE runs for it.
                if (!editor.selection.isCollapsed()) deleteToStart();
                if (e.content.indexOf('<') < 0 || slowToRead(e.content)) return;
                // The inert document reads the content of a noscript element as markup, and a page reads text
                // there. So each noscript element of HTML stays aside during the read (noscriptAside).
                var tail = htmlTextStart(e.content, context), rest = tail < 0 ? '' : e.content.slice(tail);
                var holder = inertDocument.createElement('template'), contents = [], given = noscriptAside(tail < 0 ? e.content : e.content.slice(0, tail), contents, context), n;
                holder.innerHTML = context.join('');
                for (var inner = holder.content; inner.lastChild; inner = inner.lastChild);
                inner.innerHTML = given;
                noscriptTexts(holder.content, contents);
                var inText = inSvgText(inner);
                var nodes = [].slice.call(childrenOf(inner)), first = -1, after = inertDocument.createElement('div'), leaves = [];
                // In an svg text element, an element of HTML with a form stays. An element with no form and no
                // text goes, and the content around it stays. Another element with no form goes with the content
                // after it.
                for (n = 0; n < nodes.length && first < 0; n++) {
                    if (!ofHtml(nodes[n])) continue;
                    if (!inText) first = n;
                    else if (keepsForm(nodes[n])) leavesOf(nodes[n], leaves);
                    else if (formOrBlock(localNameOf(nodes[n])) || showsText.test(nodes[n].textContent)) first = n;
                    else leaves.push(nodes[n]);
                }
                for (n = 0; n < leaves.length; n++) Node.prototype.appendChild.call(after, leaves[n]);
                for (n = first; n >= 0 && n < nodes.length; n++) {
                    if (nodeTypeOf(nodes[n]) !== 1 || spaceOfElement(nodes[n]) === htmlSpace) Node.prototype.appendChild.call(after, nodes[n]);
                }
                if (inText) {
                    blocksAsBreaks(inner, shownBeforeCaret());
                    var formats = [].slice.call(childrenOf(inner));
                    for (n = 0; n < formats.length; n++) {
                        if (ofHtml(formats[n]) && hasOwn(tspanAttribute, localNameOf(formats[n]))) toTspan(formats[n], null);
                    }
                    linesIn(inner, lineStart(editor.selection.getRng().startContainer), true);
                }
                // The inert document writes a pre or textarea element with no line feed after its start tag. A
                // browser drops the first line feed there. So the markup gets that line feed again
                // (lineFeedForBrowser), with the start tags of the elements around the caret before it.
                var around = context.join('');
                var written = function (markup, inContext) {
                    var read = lineFeedForBrowser(inContext ? around + markup : markup);
                    return noscriptBack(inContext ? read.slice(around.length) : read, contents);
                };
                if (!after.firstChild && !rest) {
                    if (inner.innerHTML !== given && /<(b|strong|i|em|u|s|strike|span|br|p|div)[\s\/>]/i.test(e.content)) e.content = written(inner.innerHTML, true);
                    return;
                }
                var stays = written(inner.innerHTML.replace('{$caret}', ''), true), goes = written(after.innerHTML, false) + rest;
                var start = editor.selection.getRng().startContainer, up = nodeTypeOf(start) === 3 ? parentOf(start) : start, outerElement = null;
                for (; up && nodeTypeOf(up) === 1 && spaceOfElement(up) !== htmlSpace; up = parentOf(up)) outerElement = up;
                if (!outerElement) return;
                // The two parts are one change for the author. So the insert of the first part makes no undo
                // level of its own.
                if (stays) {
                    if (e.set) editor.selection.setContent(stays);
                    else editor.undoManager.ignore(function () { editor.execCommand('mceInsertContent', false, e.paste ? { content: stays, paste: true } : stays); });
                }
                var moved = editor.dom.createRng();
                moved.setStartAfter(outerElement);
                moved.collapse(true);
                editor.selection.setRng(moved);
                // For markup that a script sets at the selection, TinyMCE reads the range before this event. So
                // the editor sets that content itself, at the new place.
                if (e.set) {
                    e.preventDefault();
                    editor.selection.setContent(goes);
                    return true;
                }
                e.content = goes;
                return false;
            };
            editor.on('SetContent', function (e) { if (trusted && e.selection && editor.schema) breaksInDocument(); });
            editor.on('BeforeSetContent', function (e) {
                // At a caret in an element of svg or MathML, the step below writes the markup again, with an end
                // tag for each element. So the text after a plaintext start tag gets its pre element first.
                if (trusted && e.selection && editor.schema && typeof e.content === 'string' && e.content.indexOf('id="mce_marker"') < 0) {
                    var given = caretContext;
                    caretContext = sidesOfCaret().context;
                    try {
                        if (caretInForeign(caretContext)) e.content = plainAsPre(e.content);
                    } finally { caretContext = given; }
                }
                if (trusted && e.selection && editor.schema && htmlAfterForeign(e)) return;
                var outer = caretContext;
                caretContext = trusted && e.selection ? sidesOfCaret().context : null;
                try {
                    endOpenParts(e);
                    if (e.selection && !e.set && typeof e.content === 'string' && editor.schema) {
                        e.content = tagWithNoEndAsText(e.content);
                        if (trusted) e.content = withTemplateEnds(e.content);
                    }
                } finally { caretContext = outer; }
            });
            // TinyMCE puts its marker at the end of the markup of an insert, and looks for it in the document
            // after the insert. The content of a template element is no part of the document. So a marker in such
            // content stayed, and a save stored U+200B. An example is "<tr><template>x" at a caret in a table
            // cell, where TinyMCE drops the tr tag. After an insert, each such marker goes, and the caret goes
            // after the outer template element.
            editor.on('SetContent', function (e) {
                if (!e.selection) return;
                var held = null;
                var drop = function (root, outer) {
                    tinymce.each(root.querySelectorAll('template'), function (template) {
                        if (!template.content) return;
                        tinymce.each(template.content.querySelectorAll('span#mce_marker'), function (marker) {
                            marker.parentNode.removeChild(marker);
                            held = outer || template;
                        });
                        drop(template.content, outer || template);
                    });
                };
                drop(editor.getBody());
                if (!held) return;
                var range = editor.dom.createRng();
                range.setStartAfter(held);
                range.collapse(true);
                editor.selection.setRng(range);
            });
            // TinyMCE also compares two levels as a browser reads them, and a browser ignores a line feed at
            // the start of a pre element. So the delete of an empty first line was no change for TinyMCE. The
            // Undo button stayed off, and an undo did not bring the line back.
            // - For the time of the comparison, the stored level thus gets a comment when the first line
            //   of such an element changed. TinyMCE then adds the new level.
            // - TinyMCE adds the level of a typed change only at the next command, arrow key or blur. So the
            //   level of such a delete comes at the end of its key.
            var levelDocument = document.implementation.createHTMLDocument(''), comparedLevel = null, currentLevel = null;
            var emptyFirstLines = function (root) {
                return [].map.call(root.querySelectorAll('pre,textarea'), function (element) { return /^[\r\n]/.test(element.textContent) ? 1 : 0; }).join('');
            };
            var firstLineChanged = function (level) {
                if (!level || !/<(?:pre|textarea)/i.test(level.content)) return false;
                levelDocument.body.innerHTML = lineFeedForBrowser(level.content);
                var before = emptyFirstLines(levelDocument.body), now = emptyFirstLines(editor.getBody());
                return before.length === now.length && before !== now;
            };
            var restoreLevel = function () {
                if (comparedLevel) comparedLevel.level.content = comparedLevel.content;
                comparedLevel = null;
            };
            editor.on('BeforeAddUndo', function (e) {
                if (!firstLineChanged(e.lastLevel)) return;
                comparedLevel = { level: e.lastLevel, content: e.lastLevel.content };
                e.lastLevel.content += '<!-- -->';
            });
            editor.on('AddUndo', restoreLevel);
            editor.on('AddUndo Undo Redo', function (e) { currentLevel = e.level; });
            editor.on('keyup', function (e) {
                var manager = editor.undoManager;
                if ((e.keyCode !== 8 && e.keyCode !== 46) || !manager.typing || !firstLineChanged(currentLevel)) return;
                manager.typing = false;
                manager.add({}, e);
            });
            editor.on('PreInit', function () {
                // A BeforeAddUndo listener can call this method again. The level of the outer call then
                // keeps its comment until the end of that call.
                var add = editor.undoManager.add;
                editor.undoManager.add = function () {
                    var outer = comparedLevel;
                    comparedLevel = null;
                    try { return add.apply(this, arguments); } finally {
                        restoreLevel();
                        comparedLevel = outer;
                    }
                };
                tinymce.each(['undo', 'redo', 'extra'], function (name) {
                    var write = editor.undoManager[name];
                    editor.undoManager[name] = function () {
                        writesLevel++;
                        try { return write.apply(this, arguments); } finally { writesLevel--; }
                    };
                });
            });
            editor.on('init', function () { editor.startContent = lineFeedForBrowser(String(editor.startContent || '')); });
            // The list plugin of TinyMCE reads each child of a ul or ol element as a list item. It gave
            // the name li to a child element with another name, so <ul><a href="/x">one</a></ul> lost
            // its link. At a text or a comment there, it stopped with an error. So before a list
            // command, and before a key that changes a list, each such child goes into an li element.
            // - A block gets an li element of its own. Inline nodes that follow one another share one.
            // - Nodes that show nothing, such as a comment, go into the li element beside them.
            // - The lists are those that the selection touches, each with its outer and inner lists.
            // - A template element between two list items can hold the items of a script of the page,
            //   such as an Alpine x-for list. TinyMCE leaves it in its place at the Enter, Backspace and
            //   Delete keys, so the editor does too. The list plugin deletes its content at the Tab key
            //   and at most list commands. It also does so at the Backspace key at the start of a list
            //   (atStartOfList). So at these places, the element goes into the li element beside it.
            var listChange = /^(indent|outdent|insertunorderedlist|insertorderedlist|insertdefinitionlist|removelist)$/i;
            // A form element gives each of its controls as a property under the name of the control,
            // also under a name such as "parentNode". So this code reads the tree of the document
            // with the getters of the class.
            var domGetter = function (name) {
                var read = Object.getOwnPropertyDescriptor(Node.prototype, name);
                return function (node) { return read && read.get ? read.get.call(node) : node[name]; };
            };
            var parentOf = domGetter('parentNode'), previousOf = domGetter('previousSibling'), nextOf = domGetter('nextSibling');
            var childrenOf = domGetter('childNodes'), nodeTypeOf = domGetter('nodeType'), nodeNameOf = domGetter('nodeName');
            // The same for a property of the class Element.
            var elementGetter = function (name) {
                var read = Object.getOwnPropertyDescriptor(Element.prototype, name);
                return function (element) { return read && read.get ? read.get.call(element) : element[name]; };
            };
            var spaceOfElement = elementGetter('namespaceURI'), localNameOf = elementGetter('localName');
            var isListOrItem = function (node, templateStays) {
                if (nodeTypeOf(node) !== 1) return false;
                return /^(LI|UL|OL)$/.test(nodeNameOf(node)) || (templateStays === true && nodeNameOf(node) === 'TEMPLATE');
            };
            var showsNothing = function (node) {
                if (nodeTypeOf(node) === 3) return !/[^ \t\r\n]/.test(node.nodeValue);
                return nodeTypeOf(node) !== 1 || /^(SCRIPT|STYLE|TEMPLATE)$/.test(nodeNameOf(node)) ||
                    Element.prototype.getAttribute.call(node, 'data-mce-type') === 'bookmark';
            };
            // The nearest li element of the list before or after the item. A list between the
            // two does not end the search.
            var nearItem = function (item, before) {
                for (var near = before ? item.previousSibling : item.nextSibling; near; near = before ? near.previousSibling : near.nextSibling) {
                    if (near.nodeName === 'LI') return near;
                }
                return null;
            };
            var itemsOfList = function (list, templateStays) {
                var blocks = editor.schema.getBlockElements(), made = [], run = null, node = list.firstChild, next;
                while (node) {
                    next = nextOf(node);
                    if (isListOrItem(node, templateStays)) run = null;
                    else {
                        var block = nodeTypeOf(node) === 1 && blocks[nodeNameOf(node)];
                        if (!run || block) { run = editor.dom.create('li'); list.insertBefore(run, node); made.push(run); }
                        run.appendChild(node);
                        if (block) run = null;
                    }
                    node = next;
                }
                for (var m = 0; m < made.length; m++) {
                    var item = made[m], shows = false, before = nearItem(item, true), after = before ? null : nearItem(item, false);
                    for (node = item.firstChild; node && !shows; node = nextOf(node)) shows = !showsNothing(node);
                    // A list with no other li element keeps this one.
                    if (shows || (!before && !after)) continue;
                    if (before) {
                        // The list plugin reads an item only to the first list in it, and drops what stands
                        // after that list. So the nodes go before that list.
                        var inner = before.firstChild;
                        while (inner && !/^(UL|OL)$/.test(nodeNameOf(inner))) inner = nextOf(inner);
                        while (item.firstChild) before.insertBefore(item.firstChild, inner);
                    } else {
                        while (item.lastChild) after.insertBefore(item.lastChild, after.firstChild);
                    }
                    list.removeChild(item);
                }
            };
            // A true value of "saved" adds no undo level, because a call before this one did. The result
            // is true when the function changed a list.
            // - An earlier call, at which the template elements stay, moves a comment into an li element on
            //   the other side of one. "templates" holds each template element of a list with its
            //   neighbours before that call. In one li element with a neighbour, it goes back beside it.
            var itemsOfLists = function (templateStays, saved, templates) {
                var body = editor.getBody(), rng = editor.selection.getRng(), lists = body.querySelectorAll('ul,ol'), changed = [];
                for (var i = 0; i < lists.length; i++) {
                    var outer = lists[i], loose = false, node;
                    for (node = lists[i].parentNode; node && node !== body; node = parentOf(node)) if (isListOrItem(node) && nodeNameOf(node) !== 'LI') outer = node;
                    for (node = lists[i].firstChild; node && !loose; node = nextOf(node)) loose = !isListOrItem(node, templateStays);
                    if (loose && rng.intersectsNode(outer)) changed.push(lists[i]);
                }
                if (!changed.length) return false;
                // The move of a node resets a range that ends in it. So the two ends are set again.
                var end = function (container, offset) {
                    return changed.indexOf(container) < 0 ? [container, offset] : [container, container.childNodes[offset] || null, true];
                };
                var from = end(rng.startContainer, rng.startOffset), to = end(rng.endContainer, rng.endOffset), again = editor.dom.createRng();
                var place = function (saved, set, setBefore) {
                    if (!saved[2]) set.call(again, saved[0], saved[1]);
                    else if (saved[1]) setBefore.call(again, saved[1]);
                    else set.call(again, saved[0], saved[0].childNodes.length);
                };
                if (!saved) editor.undoManager.add();
                for (var c = 0; c < changed.length; c++) itemsOfList(changed[c], templateStays);
                for (var t = (templates || []).length - 1; t >= 0; t--) {
                    var template = templates[t][0], before = templates[t][1], after = templates[t][2], item = parentOf(template);
                    if (after && parentOf(after) === item) item.insertBefore(template, after);
                    else if (before && parentOf(before) === item) item.insertBefore(template, nextOf(before));
                }
                place(from, again.setStart, again.setStartBefore);
                place(to, again.setEnd, again.setEndBefore);
                editor.selection.setRng(again);
                return true;
            };
            editor.on('BeforeExecCommand', function (e) { if (listChange.test(e.command)) itemsOfLists(); }, true);
            // At a paste of one list into a list item, TinyMCE puts the li elements of the pasted list beside
            // that item. It lost each other child of the pasted list, and also a text or an element such as
            // img directly after that list.
            // - So each such child goes into an li element, as at a list command (itemsOfList). A list directly
            //   in the pasted list goes into the li element before it, as with fix_list_elements.
            // - With a text or such an element after the list, the pasted list goes into the item whole.
            //   An empty text node after it prevents the other way of TinyMCE.
            // - With the caret in an inline element, TinyMCE runs no node filter for the paste. So this code
            //   changes the tree that the parse function returns.
            var hidesInList = function (node) {
                if (node.type === 3) return !/[^ \t\r\n]/.test(node.value);
                return node.type !== 1 || /^(template|link|br)$/.test(node.name) || showsNoContent.test(node.name);
            };
            var isList = function (node) { return node.name === 'ul' || node.name === 'ol'; };
            var itemsOfPastedList = function (list) {
                var made = [], run = null, node = list.firstChild, next, i;
                for (; node; node = next) {
                    next = node.next;
                    if (node.name === 'li') { run = null; continue; }
                    if (isList(node)) {
                        run = null;
                        if (node.prev && node.prev.name === 'li') { node.prev.append(node); continue; }
                        var holder = new tinymce.html.Node('li', 1);
                        holder.attr('style', 'list-style-type: none');
                        node.wrap(holder);
                        continue;
                    }
                    var block = tinymceBlock(node.name);
                    if (!run || block) {
                        run = new tinymce.html.Node('li', 1);
                        list.insert(run, node, true);
                        made.push(run);
                    }
                    run.append(node);
                    if (block) run = null;
                }
                for (i = 0; i < made.length; i++) {
                    var item = made[i], before = item.prev, after = item.next, child = item.firstChild;
                    while (child && hidesInList(child)) child = child.next;
                    while (before && before.name !== 'li') before = before.prev;
                    while (after && after.name !== 'li') after = after.next;
                    if (child || (!before && !after)) continue;
                    var start = before ? null : after.firstChild;
                    while (item.firstChild) {
                        if (start) after.insert(item.firstChild, start, true);
                        else (before || after).append(item.firstChild);
                    }
                    item.remove();
                }
                // TinyMCE drops a last li element that holds nothing or only a br element. With no other li
                // element, it then stops with an error. So such a list gets an empty li element to drop.
                if (made.length && list.firstChild === list.lastChild) list.append(new tinymce.html.Node('li', 1));
            };
            var keepPastedList = function (root) {
                var insert = inserts[inserts.length - 1], item = insert && insert.paste && blockOf(editor.selection.getNode());
                if (!item || nodeNameOf(item) !== 'LI') return;
                var list = root.firstChild, last = root.lastChild;
                if (list && list.name === 'meta') list = list.next;
                if (last && last.attr('id') === 'mce_marker') last = last.prev;
                if (!list || !last || !isList(list) || (last !== list && last.prev !== list)) return;
                // TinyMCE drops a node after the list when the node shows nothing (isEmpty), also an element
                // with an attribute. It also drops a node with only a br element or a non-breaking space. With
                // another node there, the pasted list goes into the item whole.
                var held = last.firstChild, dropped = last.isEmpty(editor.schema.getNonEmptyElements()) ||
                    (held === last.lastChild && (held.name === 'br' || held.value === '\u00a0'));
                if (last !== list && !dropped) return;
                // A text with only white space is no content. So is a br element or an empty block with
                // no attribute.
                var plain = (last.name === 'br' || (tinymceBlock(last.name) && last.name !== 'hr')) && !last.attributes.length;
                if (last === list || plain || (last.type === 3 && !shows.test(last.value))) { itemsOfPastedList(list); return; }
                var end = new tinymce.html.Node('#text', 3);
                end.value = '';
                root.insert(end, last);
            };
            editor.on('init', function () {
                var parse = editor.parser.parse;
                editor.parser.parse = function (markup, args) {
                    var root = parse.apply(this, arguments);
                    if (args && args.context) keepPastedList(root);
                    return root;
                };
            });
            // At the Backspace key at the start of a list, the list plugin makes a paragraph of the
            // first item. It reads each child of the list as an item then, as at a list command.
            // - True at such a place: no list item holds the content before the caret.
            // - As for the plugin, that content is a text, an element such as img, or an li element with
            //   no child. The plugin looks for it only in the table cell of the caret.
            var atStartOfList = function () {
                var rng = editor.selection.getRng(), start = rng.startContainer, offset = rng.startOffset, children = childrenOf(start);
                var root = editor.dom.getParent(start, 'td,th') || editor.getBody(), content = editor.schema.getNonEmptyElements();
                var inItem = function (node) {
                    while (node && node !== root && nodeNameOf(node) !== 'LI') node = parentOf(node);
                    return !!node && node !== root;
                };
                if (!rng.collapsed || !inItem(editor.selection.getStart())) return false;
                // A caret can be in an element, and not in a text. As the plugin does, the code then takes
                // the child at the caret. If that child is no text, it takes the text before the child, or
                // else the text after it.
                if (children.length) {
                    var child = children[Math.min(offset, children.length - 1)], before = previousOf(child), after = nextOf(child);
                    offset = offset >= children.length ? 1 : 0;
                    start = child;
                    if (nodeTypeOf(child) !== 3) {
                        offset = before && nodeTypeOf(before) === 3 ? 1 : 0;
                        if (offset) start = before;
                        else if (after && nodeTypeOf(after) === 3) start = after;
                    }
                }
                if (nodeTypeOf(start) === 3 && offset > 0 && start.nodeValue) return false;
                var walker = root.ownerDocument.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT), node;
                walker.currentNode = start;
                while ((node = walker.previousNode())) {
                    var name = nodeNameOf(node);
                    if (nodeTypeOf(node) === 3 ? node.nodeValue : content[name] || (name === 'LI' && !childrenOf(node).length)) return !inItem(node);
                }
                return true;
            };
            // Tab, Enter, Backspace and Delete. A template element stays in its place at the last three,
            // except at Backspace at the start of a list.
            // - For TinyMCE, a list or an item that holds only a template element is empty. So the list
            //   plugin removed an inner list with such an element when its last item went.
            // - For TinyMCE, an element with a data-mce-bookmark attribute is content. So each template
            //   element in a list gets that attribute, with the mark of the editor as its value. Content
            //   gets it when TinyMCE writes it into the document, and a new list gets it at the end of the
            //   command. So a key adds no undo level for it.
            var keepTemplates = function () {
                tinymce.each(editor.getBody().querySelectorAll('ul template,ol template,dl template'), function (template) {
                    var value = template.getAttribute('data-mce-bookmark');
                    if (!isMarked(value)) template.setAttribute('data-mce-bookmark', withMark(value));
                });
            };
            editor.on('PreInit', function () { editor.serializer.addAttributeFilter('data-mce-bookmark', takeMarksOff); });
            editor.on('SetContent', keepTemplates);
            editor.on('ExecCommand', function (e) { if (listChange.test(e.command)) keepTemplates(); }, true);
            // With no selected text, a Backspace or a Delete key deletes one character or joins two blocks. A join
            // of a paragraph with the last item of the list before it also removed a template element between
            // the two. So the editor reads the template elements before the delete, each with the other child
            // nodes of its parent. After the delete, it puts a removed one back after the nearest child node
            // before it. When each of those nodes went too, it goes before the nearest one after it.
            // - The list plugin changes the document at the keydown event, and a browser between its
            //   beforeinput and input events. Some keys of macOS and of a touch screen give only these two.
            // - When the join also removes the list, the element goes with it.
            var childrenOfKey = [];
            var readTemplates = function () {
                // A parent gets this object at its first template element, because a search in a list of
                // the parents took long for thousands of lists.
                var read = {};
                childrenOfKey = [];
                if (editor.selection.getRng().toString()) return;
                tinymce.each(editor.getBody().querySelectorAll('template'), function (template) {
                    var parent = parentOf(template);
                    if (parent.camaRead === read) return;
                    parent.camaRead = read;
                    childrenOfKey.push([].slice.call(childrenOf(parent)));
                });
            };
            var putTemplatesBack = function () {
                var body = editor.getBody();
                var nearest = function (nodes, from, step) {
                    for (var n = from + step; n >= 0 && n < nodes.length; n += step) if (Node.prototype.contains.call(body, nodes[n])) return nodes[n];
                    return null;
                };
                tinymce.each(childrenOfKey, function (nodes) {
                    for (var n = 0; n < nodes.length; n++) {
                        if (nodeNameOf(nodes[n]) !== 'TEMPLATE' || Node.prototype.contains.call(body, nodes[n])) continue;
                        var before = nearest(nodes, n, -1), near = before || nearest(nodes, n, 1);
                        if (near) parentOf(near).insertBefore(nodes[n], before ? nextOf(before) : near);
                    }
                });
            };
            editor.on('input keyup', function () {
                putTemplatesBack();
                childrenOfKey = [];
            });
            editor.on('init', function () {
                editor.on('keydown', putTemplatesBack);
                editor.dom.bind(editor.getBody(), 'beforeinput', function (e) { if (/^delete/.test(e.inputType)) readTemplates(); });
            });
            editor.on('keydown', function (e) {
                childrenOfKey = [];
                if (e.keyCode !== 9 && e.keyCode !== 13 && e.keyCode !== 8 && e.keyCode !== 46) return;
                keepTemplates();
                var templates = [].map.call(editor.getBody().querySelectorAll('ul>template,ol>template'), function (template) {
                    return [template, previousOf(template), nextOf(template)];
                });
                var changed = itemsOfLists(e.keyCode !== 9);
                // The caret can be in a child that is an item only after that call.
                if (e.keyCode === 8 && atStartOfList()) itemsOfLists(false, changed, templates);
                if (e.keyCode === 8 || e.keyCode === 46) readTemplates();
            }, true);
            // TinyMCE moves a caret at the start of a text into the node before that text. It does so after a
            // key, a mouse click and a change of the focus. With a comment, a processing instruction or a template element
            // there, the next insert stopped with an error, or broke that element. The same applied to the text
            // of an element such as style (showsNoContent) or textarea. So such a caret stays in its place.
            editor.on('init', function () {
                var normalize = editor.selection.normalize;
                editor.selection.normalize = function () {
                    var before = editor.selection.getRng().cloneRange(), after = normalize.apply(this, arguments), node = after.startContainer;
                    var name = nodeNameOf(nodeTypeOf(node) === 3 ? parentOf(node) : node);
                    if (!after.collapsed || (nodeTypeOf(node) !== 7 && nodeTypeOf(node) !== 8 && !/^(TEMPLATE|TEXTAREA)$/.test(name) && !showsNoContent.test(name))) return after;
                    editor.selection.setRng(before);
                    return before;
                };
            });

            // An element can have two attributes with one name. The HTML parser keeps the first one, so
            // a page shows the first one and the save scan reads only the first one. TinyMCE reads a
            // style, href or src value from a list by name, which holds the last one, and stores it at
            // a save. So this filter keeps only the first attribute of each name.
            // - A node filter runs before the attribute filter of TinyMCE that reads these values.
            // - A node filter needs the name of each element, so it gets each name of the schema. A
            //   schema can admit an element by a pattern, such as "*[*]", and then does not hold its
            //   name. So the parse function of the editor gives the filter to each tag name of the
            //   markup before the parse.
            // - Another node filter can read these values and write them again. The media plugin has such
            //   a filter, and TinyMCE has one for a strike element. So this filter is the first node
            //   filter of each name.
            // - TinyMCE parses markup that insertContent puts at the caret two times when that markup is
            //   not valid there. An example is a paragraph in a paragraph. TinyMCE marks the first parse
            //   as invalid, runs no filter on it, and writes it with the last attribute of each name.
            //   The filters of the second parse thus get one attribute. So the parse function of the
            //   editor removes the later attributes of a parse that TinyMCE marks as invalid.
            // - The paste plugin parses a paste with a parser of its own, and writes the last attribute
            //   of each name. So the paste filter below removes the later attributes too.
            var keepFirstAttributes = function (node) {
                var attrs = node.attributes, seen = Object.create(null), kept = 0;
                if (!attrs) return;
                // One pass moves the kept attributes to the front of the list. A splice for each later
                // attribute took very long for a tag with many copies of one attribute.
                for (var j = 0; j < attrs.length; j++) {
                    if (seen[attrs[j].name]) continue;
                    seen[attrs[j].name] = true;
                    attrs.map[attrs[j].name] = attrs[j].value;
                    attrs[kept++] = attrs[j];
                }
                attrs.length = kept;
            };
            var keepFirstOfEach = function (nodes) {
                for (var i = 0; i < nodes.length; i++) keepFirstAttributes(nodes[i]);
            };
            editor.on('PreInit', function () {
                var parser = editor.parser, parse = parser.parse;
                // TinyMCE puts a marker after markup that goes in at the caret. It moves the marker
                // into the last block of that markup when a span element is a valid child there. A
                // noscript element is such a block, and the document reads its content as text. So
                // the marker stayed in that text, and a save stored it. A span element is thus no
                // valid child of a noscript element, and the marker stays after that element.
                var noscriptRule = editor.schema.children.noscript;
                if (noscriptRule) delete noscriptRule.span;
                var filtered = Object.create(null), added = null, tagStart = /<([A-Za-z][A-Za-z0-9\-_:.]*)/g;
                // Gives the filter to a name one time. TinyMCE raises an error when a name that each
                // object has, such as "constructor", gets a filter.
                var filterName = function (name) {
                    if (filtered[name] || name in Object.prototype) return;
                    filtered[name] = true;
                    parser.addNodeFilter(name, keepFirstOfEach);
                    added = added || Object.create(null);
                    added[name] = true;
                };
                // Puts the filter first in the list of each name that got it after the last call.
                // - One read of the lists serves all these names. A read for each name took very long
                //   for markup with many tag names.
                // - An old TinyMCE 4, such as 4.7.4, cannot give the lists. The filter then runs after
                //   the node filters that TinyMCE added before it.
                var putFiltersFirst = function () {
                    var names = added;
                    added = null;
                    if (!names || !parser.getNodeFilters) return;
                    tinymce.each(parser.getNodeFilters(), function (list) {
                        if (names[list.name]) list.callbacks.unshift(list.callbacks.pop());
                    });
                };
                // TinyMCE finds a node filter by the name of the node. A rule of the schema can give an
                // element another name, and code can add such a rule at any time. So each tag gives the
                // filter to its name, and to the name that its rule gives at that time.
                var filterTag = function (name) {
                    var rule = editor.schema.getElementRule(name);
                    filterName(name);
                    if (rule && rule.outputName) filterName(rule.outputName);
                };
                for (var name in editor.schema.elements) filterTag(name);
                putFiltersFirst();
                // A browser ignores one line feed directly after the start tag of a pre or textarea
                // element. So the document of the editor does not hold it. The parser gives such an
                // element an attribute with the mark of the editor, and the serializer then writes
                // that line feed again (above).
                // - A tag can follow the start tag directly in the markup (tagAfterPre, below). When
                //   TinyMCE removed that element, a line feed after it is the first text now. That
                //   line feed is content, and a browser ignores the first line feed of the markup
                //   that TinyMCE writes. So the text gets one more line feed, and no mark.
                parser.addNodeFilter('pre,textarea', function (nodes) {
                    for (var i = 0; i < nodes.length; i++) {
                        var first = nodes[i].firstChild, afterTag = nodes[i].attr(firstName) !== undefined;
                        if (afterTag) nodes[i].attr(firstName, null);
                        if (!first || first.type !== 3 || !startsWithLineFeed(first.value.replace(/^\r\n?/, '\n'))) continue;
                        if (afterTag && !notHtml(nodes[i])) first.value = '\n' + first.value;
                        else nodes[i].attr('data-cama-lf', withMark(nodes[i].attr('data-cama-lf')));
                    }
                });
                // In the document of the editor, TinyMCE gives a table element a class of its own,
                // or removes that class. It does the same for an a element with no href value. An
                // empty class attribute of such an element then went from the document, and so from
                // the save.
                // - The parser gives such an element an attribute with the mark of the editor,
                //   directly after its class attribute.
                // - At a save, that attribute becomes the empty class attribute again, unless the
                //   element has a class of the author by then (emptyClassOf).
                parser.addNodeFilter('table,a', function (nodes) {
                    for (var i = 0; i < nodes.length; i++) {
                        var attributes = nodes[i].attributes;
                        if (!attributes) continue;
                        if ('data-cama-class' in attributes.map) {
                            if (attributes.map['class'] === '') nodes[i].attr('data-cama-class', withMark(attributes.map['data-cama-class']));
                            continue;
                        }
                        for (var a = 0; a < attributes.length; a++) {
                            if (attributes[a].name !== 'class' || attributes[a].value !== '') continue;
                            attributes.splice(a + 1, 0, { name: 'data-cama-class', value: editorMark });
                            attributes.map['data-cama-class'] = editorMark;
                            break;
                        }
                    }
                });
                parser.parse = function (html, args) {
                    var tag;
                    // sameReferences is below. TinyMCE then reads each character reference as a browser.
                    html = sameReferences(html);
                    // The editor of a trusted role has those two rules in carryNames (below).
                    if (!trusted) html = breaksWithNotes(openTags(html));
                    // An insert at a caret in a pre element (markForPre, below). TinyMCE gives the
                    // insert argument also to setContent, which replaces the whole content. So
                    // the test reads the context argument and the selection argument.
                    var marked = args && (args.context || args.selection) && typeof html === 'string' && preOfSelection() ? markForPre(html) : null;
                    // The white space of a pre element that holds a code element (markInPre, below).
                    var plain = html, inPre = !trusted && marked === null && typeof html === 'string' ? markInPre(html) : null;
                    if (marked !== null) html = marked;
                    if (inPre !== null) html = inPre;
                    // The white space beside an element that shows nothing (markGaps, below).
                    if (marked === null && !(args && (args.context || args.selection) && preOfSelection())) {
                        var inContext = !!(args && (args.context || args.selection));
                        plain = markGaps(plain, inContext);
                        html = markGaps(html, inContext);
                    }
                    tagStart.lastIndex = 0;
                    while ((tag = tagStart.exec(html))) filterTag(tag[1].toLowerCase());
                    putFiltersFirst();
                    var root = parse.call(this, tagAfterPre(html), args);
                    if (inPre !== null && marksOutside(root)) root = parse.call(this, tagAfterPre(html = plain), args);
                    if (!trusted && typeof html === 'string' && html.indexOf(breakNote) >= 0) dropBreakNotes(root);
                    if (marked !== null || (typeof html === 'string' && (html.indexOf(insertMark) >= 0 || html.indexOf(gapMark) >= 0))) unmarkTree(root);
                    if (args && args.invalid) {
                        for (var node = root; node; node = node.walk()) keepFirstAttributes(node);
                    }
                    return root;
                };
            });

            // By default, TinyMCE removes an href or src value that it reads as a script URL. It removes
            // the value before a node filter gets the attributes, so a later attribute of that name took
            // the place of the first one. So this setup turns that filter off, and the editor removes no
            // URL value. The save scan refuses a script URL of a role that it does not trust.
            // - The settings of the page win: allow_script_urls: false gives the URL filter of TinyMCE.
            // - This setup sets the value, and the default settings do not hold it. An editor of a page
            //   with its own setup has no first-attribute filter. The URL filter of TinyMCE is then its
            //   guard against a later script URL, which the save scan does not read.
            // - An iframe with a javascript: src then runs its script in the editor, as on a page
            //   (intended).
            // - The paste plugin parses a paste with a parser of its own, which keeps the URL filter.
            // - TinyMCE reads some character references in another way than the HTML parser, such as
            //   "&#106q;", which it reads as "j". sameReferences below writes such a reference again.
            //   TinyMCE also removes each U+FEFF at a save. The save scan refuses both in an
            //   attribute value of a role that it does not trust.
            if (!('allow_script_urls' in editor.settings)) editor.settings.allow_script_urls = true;

            // The paste plugin gives a paste with a mark of Word to its Word filter before the paste
            // filter below gets it. That Word filter writes the last of two attributes with one name.
            // So keepFirstInMarkup removes the later attributes of pasted markup before the paste
            // plugin reads it.
            // - It changes only a tag that has two attributes with one name. The paste plugin reads
            //   the text of the other markup too, so that text stays as it is.
            // - It keeps its change only when the parser of TinyMCE reads the same markup in the
            //   changed text, without the later attributes.
            // - The paste plugin can make a tag with two attributes with one name after that, for
            //   example when it removes an img tag. Such a tag keeps the last one (intended).
            // - The paste event below gives the plugin a clipboard with the new markup. The paste
            //   command and a drop call the pasteHtml function of the plugin.
            // - The editor of a trusted role keeps an attribute name such as "@click.outside" whole
            //   (carryNames, below). So keepFirstInMarkup reads such a name whole too, but not in a
            //   paste with a mark of Word (wordContent).
            // The markupToken pattern finds the tokens of the parser of TinyMCE. As that parser, the
            // code below adds a ">" after the markup. Without it, the pattern takes very long for a
            // tag that the markup leaves open.
            var markupToken = /<(?:!--[\s\S]*?--!?>|!\[CDATA\[[\s\S]*?\]\]>|!DOCTYPE[\s\S]*?>|\?[^\s\/<>]+ ?[\s\S]*?[?\/]>|\/[A-Za-z][A-Za-z0-9\-_:.]*>|([A-Za-z][A-Za-z0-9\-_:.]*)((?:\s+[^"'>]+(?:"[^"]*"|'[^']*'|[^>]*))*|\/|\s+)>)/g;
            // TinyMCE reads the raw text of some elements to the place that a pattern of the schema gives.
            // It calls only the exec method of that pattern. A plugin can give an object of its own
            // with that method, as camaleon_editor does for a script element.
            var isEndPattern = function (pattern) { return !!pattern && typeof pattern.exec === 'function'; };
            // Only an element that is void for a browser has no content. For TinyMCE, an isindex element
            // is void too. A browser renames an image start tag to img.
            var voidElements = /^(area|base|basefont|bgsound|br|col|embed|frame|hr|image|img|input|keygen|link|meta|param|source|track|wbr)$/;
            // A name in lower case, as a browser reads it. A browser changes only the letters A to Z. The method
            // toLowerCase also changes other characters, such as U+212A to "k".
            var lowerCase = function (name) {
                return name.replace(/[A-Z]+/g, function (upper) { return upper.toLowerCase(); });
            };
            // A pattern for the tokens that a browser reads. A token is a whole tag, or the start of a
            // comment, a doctype, a processing instruction or a CDATA section. The caller adds a ">" to
            // the markup.
            // - A tag name ends only at the white space of HTML, at "/" or at ">". A quote starts a value
            //   only after an attribute name and "=".
            // - A value with a first quote and no second one goes to the end of the markup. A browser drops such
            //   a tag. The token then goes past the markup without the added ">", as each tag with no end.
            // - TinyMCE ends such a value at the first ">". With "asTinymce", the pattern reads it as a value with
            //   no quotes, which ends at white space or at ">" (withoutOpenTag, scriptsOf).
            var browserTokens = function (asTinymce) {
                if (asTinymce) return /<(!--|[!?]|\/(?![a-z]))|<(\/?)([a-z][^\t\n\f\r \/>]*)(?:[\t\n\f\r \/]|(?:=[^\t\n\f\r \/>=]*|[^\t\n\f\r \/>=]+)(?:[\t\n\f\r ]*=[\t\n\f\r ]*(?:"[^"]*"|'[^']*'|([^\t\n\f\r >]*)))?)*>/gi;
                return /<(!--|[!?]|\/(?![a-z]))|<(\/?)([a-z][^\t\n\f\r \/>]*)(?:[\t\n\f\r \/]|(?:=[^\t\n\f\r \/>=]*|[^\t\n\f\r \/>=]+)(?:[\t\n\f\r ]*=[\t\n\f\r ]*(?:"[^"]*(?:"|$)|'[^']*(?:'|$)|([^\t\n\f\r >]*)))?)*(?:>|$)/gi;
            };
            // The place after a token that is no tag, as a browser reads it. A comment ends at "-->" or
            // "--!>", and "<!-->" and "<!--->" are whole comments. With cdata, a CDATA section ends at "]]>".
            // Each other token ends at its first ">".
            var afterToken = function (source, token, cdata) {
                var at = token.index;
                if (token[1] === '!--') {
                    var short = /^<!---?>/.exec(source.slice(at, at + 6)), close = /--!?>/g;
                    close.lastIndex = at + 4;
                    var found = short ? null : close.exec(source);
                    return short ? at + short[0].length : found ? found.index + found[0].length : source.length;
                }
                var section = cdata && source.slice(at, at + 9) === '<![CDATA[';
                var stop = section ? source.indexOf(']]>', at) : source.indexOf('>', at);
                return stop < 0 ? source.length : stop + (section ? 3 : 1);
            };
            // Gives the list of namespaces the text of a CDATA section, when the token starts one. "after" is the
            // place after the token, and "length" the length of the source without the added ">".
            var sectionText = function (spaces, text, token, after, length) {
                if (text.slice(token.index, token.index + 9) === '<![CDATA[') spaces.between(text, token.index + 9, after > length ? length : after - 3);
            };
            // The elements of HTML that hold raw text for a browser.
            var textElement = /^(script|style|title|textarea|iframe|xmp|noembed|noframes|noscript)$/;
            var tableParts = /^(table|tbody|thead|tfoot|tr|td|th|caption|colgroup)$/;
            var formatting = /^(a|b|big|code|em|font|i|nobr|s|small|strike|strong|tt|u)$/;
            // An end tag of these names ends each element on top of its element, unless a scope
            // element (scopeOf) stands between.
            var endsInScope = /^(address|applet|article|aside|blockquote|button|center|details|dialog|dir|div|dl|fieldset|figcaption|figure|footer|header|hgroup|listing|main|marquee|menu|nav|object|ol|pre|search|section|select|summary|template|ul|p|li|dd|dt|h[1-6]|table|tbody|thead|tfoot|tr|td|th|caption|colgroup)$/;
            // The names that the list of namespaces gives an element of svg or MathML. For a browser, such an
            // element that holds HTML, such as foreignObject, is a scope element and a special element
            // (holderName). No rule names another such element (foreignEntry).
            var holderName = '#holder', foreignEntry = '#foreign';
            var scopeNames = 'applet|caption|html|table|td|th|marquee|object|select|template|' + holderName;
            var scopes = new RegExp('^(' + scopeNames + ')$'), buttonScope = new RegExp('^(' + scopeNames + '|button)$');
            var inTable = /^(html|table|template)$/;
            var scopeOfName = {
                // A template end tag has no scope: it ends each element on top of its element.
                template: /^$/, table: inTable, tr: inTable, tbody: inTable, thead: inTable, tfoot: inTable,
                td: inTable, th: inTable, caption: inTable, colgroup: inTable,
                li: new RegExp('^(' + scopeNames + '|ol|ul)$'), p: buttonScope
            };
            var scopeOf = function (name) { return hasOwn(scopeOfName, name) ? scopeOfName[name] : scopes; };
            // The end tag of another element ends nothing when one of these elements stands on top of its
            // element. The end tag of a formatting element keeps each of them. For Chrome 159, a dialog
            // and a search element are not in this list.
            var special = /^(address|applet|article|aside|blockquote|body|button|caption|center|colgroup|dd|details|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frameset|h[1-6]|head|header|hgroup|html|li|listing|main|marquee|menu|nav|noscript|object|ol|p|pre|section|select|summary|table|tbody|td|template|tfoot|th|thead|tr|ul|#holder)$/;
            // A start tag of these names ends one element on top of it that the pattern names.
            var endsOnTop = {
                option: /^option$/, optgroup: /^option$/,
                h1: /^h[1-6]$/, h2: /^h[1-6]$/, h3: /^h[1-6]$/, h4: /^h[1-6]$/, h5: /^h[1-6]$/, h6: /^h[1-6]$/
            };
            // A start tag of these names ends an open p element, up to a button element or a scope element.
            var endsP = 'address|article|aside|blockquote|center|details|dialog|dir|div|dl|fieldset|figcaption|figure|footer|header|hgroup|main|menu|nav|ol|search|section|summary|ul|h[1-6]|pre|listing|form|li|dd|dt';
            var closesP = new RegExp('^(' + endsP + '|p|table|hr|xmp|plaintext)$');
            // The elements that a browser ends on top when a tag ends each element with an optional end tag.
            var endedOnTop = /^(dd|dt|li|optgroup|option|p|rb|rp|rt|rtc)$/;
            // A li, dd or dt tag searches its element below a div, address or p element only.
            var notItemStop = /^(address|div|p)$/;
            var itemStop = { test: function (name) { return special.test(name) && !notItemStop.test(name); } };
            // In a body, a browser ignores the tags of these names.
            var ignoredInBody = /^(html|head|body|frameset)$/;
            // Before a start tag of these names, a browser opens no formatting element again (namespaces).
            var keepsClosed = new RegExp('^(' + endsP + '|p|table|hr|plaintext|textarea|iframe|noembed|noscript|rb|rp|rt|rtc|param|source|track|base|basefont|bgsound|link|meta|noframes|script|style|template|title|html|head|body|frame|frameset|caption|col|colgroup|tbody|td|tfoot|th|thead|tr|button|option|optgroup)$');
            // A start tag of these names does not set how a template element reads a table part (namespaces).
            var templateHead = /^(link|meta|script|style|template)$/;
            // The SVG names with a capital letter. In an svg element, Chrome gives an end tag that name.
            var svgNameWithCapital = /^(altglyph(def|item)?|animate(color|motion|transform)|clippath|fe(blend|colormatrix|componenttransfer|composite|convolvematrix|diffuselighting|displacementmap|distantlight|dropshadow|flood|func[abgr]|gaussianblur|image|merge|mergenode|morphology|offset|pointlight|specularlighting|spotlight|tile|turbulence)|foreignobject|glyphref|(linear|radial)gradient|textpath)$/;
            // The place after the "</script" that ends the text of a script element of HTML, or the end of the source.
            // A browser ends that text at "</script". After "<!--" and then "<script" in the text, the next
            // "</script" ends only that second level, and "-->" ends both levels.
            var scriptParts = /<!--|-->|<(\/?)script(?=[\t\n\f\r \/>])/gi;
            var scriptEnd = function (source, from) {
                var level = 0, part;
                scriptParts.lastIndex = from;
                while ((part = scriptParts.exec(source))) {
                    if (part[0] === '-->') level = 0;
                    // The two "-" of "<!--" can also start the "-->" that ends the level, at each level.
                    else if (part[0] === '<!--') { level = level || 1; scriptParts.lastIndex = part.index + 2; }
                    else if (!part[1]) { if (level === 1) level = 2; }
                    else if (level < 2) return scriptParts.lastIndex;
                    else level = 1;
                }
                return source.length;
            };
            // The script elements of a source, as a browser reads them. A browser reads the text of a script
            // element of svg or MathML as markup. So an end tag in a comment or in a CDATA section of that text
            // ends no element. The search reads the tokens as a browser reads them (browserTokens, namespaces),
            // and it skips the text of each raw text element of HTML.
            //
            // The result also tells what the source ends in. "inScript" is for a script element of svg or
            // MathML, and "part" for a comment or a section with no end. "tail" is for a tag with no end, and
            // "rawText" for the text of an element of HTML. The comments in the function give each field.
            var foreignStart = /<(?:svg|math)(?=[\t\n\f\r \/>])/i, foreignRoot = /^(svg|math)$/i;
            var templateStart = /<template(?=[\t\n\f\r \/>])/i, colStart = /<col(?=[\t\n\f\r \/>])/i;
            var scriptSearch = { source: null };
            // Markup can go in at a caret in an element of svg or MathML, such as a g element. A browser reads that
            // markup with the rules of that element. So the search then starts with the elements of svg and MathML
            // around the caret, from the outer one (caretContext). The value holds their start tags, and it is
            // null for other markup.
            // - The BeforeSetContent listener and the parse of a trusted role set the value for the time of their
            //   work. The places in the result of the search stay those of the source.
            // - A browser reads such markup as a part of a document. There, no tag of the markup ends an element
            //   around the caret. So those elements stay open in the list of namespaces (keep).
            var caretContext = null;
            var opensAround = function (spaces) {
                tinymce.each(caretContext || [], function (start) {
                    var around = lowerCase(/^<([^ >]+)/.exec(start)[1]);
                    spaces.open(around, spaces.of(around, start), start);
                });
                spaces.keep();
                return spaces.size();
            };
            var scriptsOf = function (source, all) {
                var search = scriptSearch, token, context = caretContext ? caretContext.join('') : '';
                // The same text can come as another String. The search keeps the last one, which makes the next test fast.
                if (search.source === source && search.context === context && (search.all || !all)) { search.source = source; return search; }
                // Only a source with an svg or math element needs the list of the elements outside. So does a source
                // with a template element and a col start tag: such a template element can ignore a script start tag.
                // Without "all", the search reads only such a source. The object needs each script element (all),
                // to know a start tag that only TinyMCE reads as a script.
                var tracks = !!context || source.search(foreignStart) >= 0 || (templateStart.test(source) && colStart.test(source));
                search = scriptSearch = { source: source, context: context, all: all || tracks, scripts: [], texts: [], part: '', ends: '', inScript: false, noscripts: [] };
                if (!search.all) return search;
                var text = search.text = source + '>', tokens = browserTokens(), spaces = namespaces(tracks), open = [], read, skipped = [];
                var rawNames = editor.schema ? editor.schema.getSpecialElements() : {}, openTexts = [], rawElement = null;
                var tinymceTokens = browserTokens(true);
                var aroundSize = opensAround(spaces);
                // A tail is the place of a tag that the source ends in, with the text that takes its place.
                // Keeps the first tail, and the start of the text of the script element that is open at that place.
                // It also keeps whether that place is in an svg or math element. For a plaintext start tag, it keeps the
                // place after that tag (tailPlain).
                var tails = function (at, text, plain) {
                    if (search.tail) return;
                    search.tail = [at, text];
                    search.tailScript = open.length ? open[0].text : -1;
                    search.tailIn = spaces.size() > 0;
                    search.tailPlain = plain || 0;
                };
                // Ends the text of each script element whose start tag a template element ignored (below), when the
                // tag at that place ended that template element.
                var reads = function (at) {
                    while (skipped.length && skipped[skipped.length - 1].level > spaces.templates()) skipped.pop().end = { index: at, length: 0 };
                };
                while ((token = (read = tokens.lastIndex, tokens.exec(text)))) {
                    spaces.between(text, read, token.index);
                    var tag = token[0], name = token[3] && lowerCase(token[3]), script = null, foreign = spaces.current() !== 'html';
                    if (token[1]) {
                        tokens.lastIndex = afterToken(text, token, foreign);
                        // The source ends in this comment, or in the tag below: a browser reads no tag at that place.
                        if (tokens.lastIndex > source.length) search.cut = true;
                        if (foreign) sectionText(spaces, text, token, tokens.lastIndex, source.length);
                        // The source ends in this comment or section, in an svg or math element. The comment can be in an
                        // element of HTML there, such as a b element in a title element of svg. "part" is the end that
                        // the source lacks, such as "-->" or "]]>".
                        if ((spaces.size() || open.length) && tokens.lastIndex > source.length) {
                            // A "-" at the end of the text of an open comment is a part of the end of that comment.
                            var tail = source.slice(Math.max(token.index + 4, source.length - 3));
                            search.partAt = token.index;
                            if (token[1] === '!--') search.part = /--!?$/.test(tail) ? '>' : /-$/.test(tail) ? '->' : '-->';
                            else if (foreign && text.slice(token.index, token.index + 9) === '<![CDATA[') search.part = ']]>';
                            // A browser reads "<!" as the start of a comment that ends at ">". It reads "</" before a
                            // character that is no letter in the same way.
                            else if (token[1] === '!' || (token[1] === '/' && source.length > token.index + 2)) search.part = '>';
                            // A browser drops "<?" with no ">" after it, and reads "</" at the end of the source as text.
                            else tails(token.index, token[1] === '?' ? '' : '&lt;/');
                        }
                        continue;
                    }
                    // A browser drops a tag that the source ends in. TinyMCE ends such a tag at a ">" in a value with a
                    // first quote and no second one, and reads the markup after it. The search then reads that markup
                    // too, so the object knows each script element that TinyMCE reads there (asTinymce).
                    if (token.index + tag.length > source.length) {
                        search.cut = true;
                        tails(token.index, '');
                        tinymceTokens.lastIndex = token.index;
                        token = tinymceTokens.exec(text);
                        tag = token[0];
                        if (token.index + tag.length > source.length) break;
                        tokens.lastIndex = token.index + tag.length;
                    }
                    if (token[2]) {
                        spaces.end(name);
                        if (name === 'template' && !spaces.past()) reads(token.index);
                    } else {
                        var space = spaces.of(name, tag);
                        // A "/" at the end of a value with no quotes is a part of that value.
                        var closed = tag.slice(-2) === '/>' && !(token[4] && token[4].slice(-1) === '/');
                        // A template element can ignore the start tag (ignores). It also ignores the text and the other
                        // tags after that tag, but it reads a template element. For TinyMCE, the text of the script
                        // element goes up to the end tag of the template element that ignored its start tag. So a role
                        // that is not trusted keeps no part of that text. A comment, a col tag or a template element
                        // in that text does not change this.
                        var ignored = space === 'html' && spaces.ignores(name);
                        if (name === 'script') search.scripts.push(script = { text: tokens.lastIndex, at: token.index, html: space === 'html' && !ignored });
                        // An element of svg or MathML whose content TinyMCE reads as text, such as title or style (texts).
                        // A browser reads markup there. Such an element ends as a script element of svg ends
                        // (rawTextEndPattern).
                        rawElement = space !== 'html' && name !== 'script' && hasOwn(rawNames, name) ? { text: tokens.lastIndex, at: token.index, name: name, root: spaces.size() ? spaces.at(0).name : '' } : null;
                        if (rawElement) search.texts.push(rawElement);
                        if (ignored && script) {
                            script.level = spaces.templates();
                            skipped.push(script);
                            script = null;
                        }
                        // A browser reads each character after a plaintext start tag as text, and no tag ends that text.
                        if (!ignored && space === 'html' && name === 'plaintext') {
                            tails(token.index, '', token.index + tag.length);
                            search.plainAt = token.index + tag.length;
                            break;
                        }
                        if (!ignored && space === 'html' && textElement.test(name)) {
                            if (name === 'script') {
                                var stop = scriptEnd(text, tokens.lastIndex);
                                tokens.lastIndex = stop < text.length ? stop - '</script'.length : stop;
                            } else {
                                var end = new RegExp('</' + name + '(?=[\\t\\n\\f\\r />])|$', 'ig'), textFrom = tokens.lastIndex;
                                end.lastIndex = textFrom;
                                tokens.lastIndex = end.exec(text).index;
                                if (name === 'noscript') search.noscripts.push([textFrom, Math.min(tokens.lastIndex, source.length)]);
                            }
                            // The search reads the end tag of that element here. That tag ends no element of the list.
                            var endOfText = tokens.lastIndex < text.length ? tokens.exec(text) : null;
                            // Without a whole end tag, the source ends in the text of that element. Only an element in
                            // an svg or math element gets the name "rawText".
                            var cut = endOfText && endOfText.index + endOfText[0].length > source.length;
                            if (spaces.size() && (!endOfText || cut)) search.rawText = name;
                            if (!endOfText || cut) search.openText = name;
                            // A browser drops such an end tag when a character follows its name. It reads "</textarea" at
                            // the end of the source as text.
                            if (cut && endOfText.index + 2 + name.length < source.length) tails(endOfText.index, '');
                        } else if (space === 'html' ? !voidElements.test(name) : !closed) {
                            spaces.open(name, space, tag);
                            // The search knows a script element by its entry in the list of namespaces, and not by a
                            // place in that list. A form end tag takes one element off the list, and the places after
                            // it change.
                            if (script) {
                                script.element = spaces.at(spaces.size() - 1);
                                open.push(script);
                            }
                            if (rawElement) {
                                rawElement.element = spaces.at(spaces.size() - 1);
                                openTexts.push(rawElement);
                            }
                        } else if (script) {
                            // A "/" at the end of its start tag ends an element of svg or MathML.
                            script.end = { index: tokens.lastIndex, length: 0 };
                        } else if (rawElement) {
                            rawElement.end = { index: tokens.lastIndex, length: 0 };
                        }
                    }
                    // The token ended each script element that is no longer in the list of open elements. The end of
                    // the element holds the place of that token. Its length is 0 when the token is no end tag of the
                    // element. An example is a "<p>" that a browser moves out of an svg element.
                    while (open.length && open[open.length - 1].element.ended) {
                        open.pop().end = { index: token.index, length: token[2] && name === 'script' ? tag.length : 0 };
                    }
                    while (openTexts.length && openTexts[openTexts.length - 1].element.ended) {
                        var endedText = openTexts.pop();
                        endedText.end = { index: token.index, length: token[2] && name === endedText.name ? tag.length : 0 };
                    }
                    // Past maxOpenElements open elements in one of the two lists of namespaces, the search stops. It
                    // also stops past the other limit of the list outside (past). A script element with no end in
                    // the search then ends as an element of HTML (scriptEnd).
                    if (spaces.size() > maxOpenElements || spaces.past()) {
                        search.stopped = true;
                        break;
                    }
                }
                // A browser also opens its formatting elements again at the text after the last tag.
                if (!search.stopped && !search.tail) spaces.between(text, read, source.length);
                search.inScript = !search.stopped && open.length > 0;
                search.ignored = !search.stopped && skipped.length > 0;
                // The end tags that end the first script whose start tag a template element ignored. The first one
                // ends an open element with raw text, such as a script element in a template element in that text.
                // The others end each template element, down to the one that ignored the start tag.
                search.ignoredEnds = search.ignored && search.openText ? '</' + search.openText + '>' : '';
                for (var depth = spaces.templates(); search.ignored && depth >= skipped[0].level; depth--) search.ignoredEnds += '</template>';
                search.scriptText = search.inScript ? open[0].text : -1;
                search.scriptAt = search.inScript ? open[0].at : -1;
                search.foreign = spaces.foreign();
                // The elements that are open in the svg or math element at the end of the source, from the outer one.
                // The elements around the caret are not in that list: the source gets no end tag for them.
                search.entries = [];
                for (var depth = aroundSize; depth < spaces.size(); depth++) search.entries.push({ name: spaces.at(depth).name, html: spaces.at(depth).space === 'html' });
                // A browser ignores a form end tag when the form start tag in effect names no open element (formAt).
                // The form element then stays open, and a browser can also ignore each end tag after it. The search
                // then gives only the end tags of the elements in it (open). While a template element is open, a form
                // end tag is as each other end tag. The end tags come from the top of the list. So the loop counts the
                // template and the form elements that are open at each one.
                //
                // Chrome also ends a form element around the first one at that tag, when no special element is between
                // the two (endIn). That element then gets no end tag (around).
                var formAt = spaces.formAt(), forms = spaces.forms(), templates = spaces.templates(), around = false;
                for (var last = spaces.size() - 1; search.inScript && last >= 0 && spaces.at(last) !== open[0].element; last--) {
                    var entry = spaces.at(last);
                    if (entry.space === 'html' && entry.name === 'form') {
                        if (!templates && around) {
                            around = false;
                            forms--;
                            continue;
                        }
                        if (!templates && (!formAt || forms < formAt)) {
                            search.open = true;
                            break;
                        }
                        if (!templates) {
                            formAt = 0;
                            around = true;
                        }
                        forms--;
                    } else if (entry.space === 'html' ? special.test(entry.name) : entry.stop) around = false;
                    if (entry.space === 'html' && entry.name === 'template') templates--;
                    search.ends += '</' + entry.name + '>';
                }
                return search;
            };
            // The script element whose text starts at that place, when the search read its start tag there.
            var scriptAt = function (scripts, from) {
                var low = 0, high = scripts.length;
                while (low < high) {
                    var middle = (low + high) >> 1;
                    if (scripts[middle].text < from) low = middle + 1; else high = middle;
                }
                return low < scripts.length && scripts[low].text === from ? scripts[low] : null;
            };
            // TinyMCE ends the text of a script element at the first "</script". With this object in the schema,
            // TinyMCE ends it where a browser does. TinyMCE sets lastIndex to the start of the text. From the
            // result of exec, it reads the place of the end tag (index) and the end tag ([0]). That tag is empty
            // when another tag ends the element.
            var endTagTokens = browserTokens();
            var scriptEndPattern = {
                lastIndex: 0,
                exec: function (markup) {
                    var from = this.lastIndex, search = scriptsOf(markup, true), script = scriptAt(search.scripts, from);
                    // Limit: TinyMCE reads an end tag with white space or an attribute as text. So a "</script >"
                    // after a script element that another tag ended shows as text for a role that is not trusted.
                    if (script && !script.html && (script.end || !search.stopped)) {
                        if (!script.end) return null;
                        var found = [markup.slice(script.end.index, script.end.index + script.end.length)];
                        found.index = script.end.index;
                        return found;
                    }
                    // TinyMCE reads some tags as a script start tag that a browser reads in another way. Examples
                    // are "<script" before a no-break space, and "<script>" in a comment such as "<!x <script>".
                    // The rule of TinyMCE stays for such a tag: its text ends at the first "</script".
                    if (!script && !search.stopped) {
                        var first = /<\/script[^>]*>/gi;
                        first.lastIndex = from;
                        return first.exec(markup);
                    }
                    var after = scriptEnd(markup, from);
                    if (after === markup.length) return null;
                    // The end tag as a browser reads it, with a ">" in a value. A tag that the markup ends in is no tag.
                    search.text = search.text || markup + '>';
                    endTagTokens.lastIndex = after - '</script'.length;
                    var endTag = endTagTokens.exec(search.text);
                    return endTag.index + endTag[0].length > markup.length ? null : endTag;
                }
            };
            // TinyMCE ends the text of an element such as title, style or textarea at the first end tag with the name
            // of the element. In an svg or math element, a browser reads the content of such an element as markup.
            // An end tag in a comment ends no element there. TinyMCE then stored a comment start with no end, which
            // hid the content after it on a page. With this object in the schema, TinyMCE ends such an element of
            // svg or MathML where a browser ends it. The object has the form of scriptEndPattern.
            // - For each other start tag, the object gives the result of the pattern that it replaces. Examples
            //   are the start tag of an element of HTML, and a start tag that only TinyMCE reads.
            // - The search runs only for markup with an svg or math element, or with a template element and a col
            //   tag (scriptsOf). Other markup keeps the pattern, and costs no search.
            // - A plaintext start tag of HTML ends the search, and no tag ends a plaintext element. So an element
            //   that is open at that tag has no end for a browser. TinyMCE writes its end tags into the text of
            //   the plaintext element, and with no end that text grew at each save. So such an element ends at
            //   the first end tag of the pattern after the plaintext start tag (plainAt). An end tag before
            //   that start tag ends no element for a browser: it is in a comment or in a value.
            var rawTextEndPattern = function (pattern) {
                return {
                    lastIndex: 0,
                    exec: function (markup) {
                        var from = this.lastIndex, search = scriptsOf(markup), raw = search.all ? scriptAt(search.texts, from) : null;
                        if (raw && (raw.end || !(search.stopped || search.plainAt))) {
                            if (!raw.end) return null;
                            var found = [markup.slice(raw.end.index, raw.end.index + raw.end.length)];
                            found.index = raw.end.index;
                            return found;
                        }
                        pattern.lastIndex = raw && !raw.end && !search.stopped ? search.plainAt : from;
                        return pattern.exec(markup);
                    }
                };
            };
            // Each other element with raw text gets an object too (rawTextEndPattern). The media plugin of TinyMCE
            // sets a RegExp for iframe, video, audio and object in its own PreInit listener, after the listener
            // below. So the schema puts an object in the place of each RegExp when a caller asks for the patterns.
            // An object that a plugin sets stays as it is.
            //
            // For a role that is not trusted, TinyMCE removes an svg or math element. It keeps some elements of
            // it as elements of HTML, such as video, audio, iframe and textarea. A later load ends such an element
            // at its first end tag. So such an element keeps the RegExp of TinyMCE. With an object, the first
            // save put the content after the element into it, and the second save moved that content out.
            var keepsAsHtml = function (schema, name) {
                return !trusted && schema.isValid(name) && schema.isValidChild('body', name);
            };
            var endScriptsAsBrowser = function (schema) {
                var specialOf = schema.getSpecialElements;
                schema.getSpecialElements = function () {
                    var specialElements = specialOf.call(schema);
                    tinymce.each(specialElements, function (pattern, name) {
                        if (name === 'script' || !(pattern instanceof RegExp) || keepsAsHtml(schema, name)) return;
                        specialElements[name] = rawTextEndPattern(pattern);
                    });
                    return specialElements;
                };
                // The schema gets the object also when the "special" setting of a page leaves "script" out (intended).
                // With no entry for script, TinyMCE reads the text of a script as markup. It then writes "a<b && c>d"
                // with a strong element, and that text stays in the content of a role that is not trusted.
                schema.getSpecialElements().script = scriptEndPattern;
                return schema;
            };
            // TinyMCE makes the schema directly before the PreInit event, and reads the first content after it.
            // TinyMCE runs this setup function before it fires the AddEditor event for the new editor. So a PreInit
            // listener that a plugin adds at that event runs after this one. An object that the plugin sets there
            // takes the place of this one.
            //
            // TinyMCE reads the content of a noscript element as text. At a save, it writes each character
            // reference in that text as its character. In an svg or math element, a browser reads markup in a
            // noscript element. A save then made a tag of "&lt;img&gt;" in a comment, in a text or in a value
            // there, and a page read that tag. So the serializer gets a copy of the document in which that step
            // of TinyMCE gives the text as the author wrote it.
            // - In the copy, each "&" in such a noscript element becomes "&amp;". A text and a value there also
            //   get the character references that a browser writes for them.
            // - The copy is in a document that runs no script, as the copy of TinyMCE is. Such a document
            //   writes the text of a noscript element of HTML with character references. So that text stays as
            //   it is, and TinyMCE writes its characters.
            // - A document with no such noscript element gets no copy.
            // - TinyMCE reads the content of some elements as text, such as style, and writes that text as it
            //   is. A noscript element in such an element stays as it is too (special). With the character
            //   references, its text grew at each save.
            var nbsp = String.fromCharCode(160), rawInHtml = /^(style|script|xmp|iframe|noembed|noframes|plaintext)$/;
            var attributesIn = elementGetter('attributes');
            var asReference = function (text, kind) {
                text = text.replace(/&/g, '&amp;');
                if (!kind) return text;
                if (kind === 'value') text = text.replace(/"/g, '&quot;');
                return text.replace(/</g, '&lt;').replace(/>/g, '&gt;').split(nbsp).join('&nbsp;');
            };
            // True when the element holds a noscript element of svg or MathML, also in a template element.
            var holdsForeignNoscript = function (root) {
                var search = nodeTypeOf(root) === 11 ? DocumentFragment.prototype.querySelectorAll : Element.prototype.querySelectorAll;
                var found = search.call(root, 'noscript, template');
                for (var f = 0; f < found.length; f++) {
                    var html = spaceOfElement(found[f]) === htmlSpace, name = localNameOf(found[f]);
                    if (!html && name === 'noscript') return true;
                    if (html && name === 'template' && found[f].content && holdsForeignNoscript(found[f].content)) return true;
                }
                return false;
            };
            var writeAsReferences = function (parent, inside, special, held) {
                var nodes = childrenOf(parent), raw = false, kept = false;
                if (inside && nodeTypeOf(parent) === 1 && spaceOfElement(parent) === htmlSpace) {
                    raw = rawInHtml.test(localNameOf(parent));
                    kept = localNameOf(parent) === 'noscript';
                }
                for (var c = 0; c < nodes.length; c++) {
                    var node = nodes[c], type = nodeTypeOf(node);
                    if (inside && type === 8) node.data = asReference(node.data, '');
                    if (inside && type === 3 && !kept) node.data = asReference(node.data, raw ? '' : 'text');
                    if (type !== 1) continue;
                    var html = spaceOfElement(node) === htmlSpace, name = localNameOf(node);
                    if (inside) {
                        var attributes = attributesIn(node);
                        for (var a = 0; a < attributes.length; a++) attributes[a].value = asReference(attributes[a].value, 'value');
                    }
                    var within = inside || (!html && name === 'noscript' && !held), holds = held || hasOwn(special, lowerCase(name));
                    writeAsReferences(node, within, special, holds);
                    if (html && name === 'template' && node.content) writeAsReferences(node.content, within, special, holds);
                }
            };
            var noscriptAsWritten = function (node) {
                if (!node || nodeTypeOf(node) !== 1 || !holdsForeignNoscript(node)) return node;
                var copy = document.implementation.createHTMLDocument('').importNode(node, true);
                writeAsReferences(copy, false, editor.schema.getSpecialElements(), false);
                return copy;
            };
            // True while the serializer of TinyMCE reads a node of a document that runs no script.
            var readsCopy = false;
            // A script, a plugin or a key can put an element of HTML into an svg text element with no insert and no
            // format command. So a save gives such an element its form, on the nodes of TinyMCE (formsInSvgText).
            // - Those nodes have no namespace. So the name tells which element a page moves out (movesOut).
            // - An element with no form goes after the outer svg or math element. The content after it stays,
            //   because it is no part of an insert.
            // - The functions below follow those of an insert (keepsForm, leavesOf, breaksAfter, blocksAsBreaks).
            var ofEditor = function (node) { return !!(node.attr('data-mce-type') || node.attr('data-mce-bogus')); };
            var formNode = function (node) { return node.type === 1 && (hasOwn(tspanAttribute, node.name) || /^(p|div)$/.test(node.name)) && !ofEditor(node); };
            // True for an element that a page moves out of the text of svg, and that is no br element. A page
            // moves a font element out only when it has a color, face or size attribute.
            var movesOut = function (node) {
                if (node.type !== 1 || node.name === 'br' || ofEditor(node)) return false;
                if (node.name !== 'font') return breaksOut.test(node.name);
                return node.attr('color') !== undefined || node.attr('face') !== undefined || node.attr('size') !== undefined;
            };
            // The text of a CDATA section shows too, as a section node or as a comment with the mark of a section.
            var nodeShows = function (node) {
                if (node.type === 3 || node.type === 4) return /[^\t\n\f\r \u200B\uFEFF]/.test(node.value || '');
                if (node.type === 8) return sectionShows(node.value || '');
                for (var child = node.firstChild; child; child = child.next) if (nodeShows(child)) return true;
                return false;
            };
            var nodeKeepsForm = function (node) {
                for (var child = node.firstChild; child; child = child.next) {
                    if (movesOut(child) && (formNode(child) ? !nodeKeepsForm(child) : nodeShows(child))) return false;
                }
                return true;
            };
            var nodeLeaves = function (node, moved) {
                for (var child = node.firstChild, next; child; child = next) {
                    next = child.next;
                    if (!movesOut(child)) continue;
                    withoutLineFeedMarks(child);
                    next = child.next;
                    if (formNode(child)) nodeLeaves(child, moved);
                    else moved.push(child.remove());
                }
            };
            var nodeShownBefore = function (node) {
                for (; node && node.name !== 'text'; node = node.parent) {
                    for (var s = node.prev; s; s = s.prev) if (nodeShows(s)) return true;
                    if (!node.parent || !/^(text|tspan|textpath|a)$/.test(node.parent.name)) break;
                }
                return false;
            };
            // The editor puts a wbr element with a mark beside a block in an svg element, for the line feed of the
            // serializer (indentMark). The mark goes with an element that leaves its place.
            var lineFeedMark = function (node) { return !!node && node.type === 1 && node.name === 'wbr' && node.attr('data-cama-indent') !== undefined; };
            var withoutLineFeedMarks = function (node) {
                if (lineFeedMark(node.prev)) node.prev.remove();
                if (lineFeedMark(node.next)) node.next.remove();
            };
            var breakNode = function () { var br = new tinymce.html.Node('br', 1); br.shortEnded = true; return br; };
            // A new tspan node in the place of that node, with its attributes and its child nodes.
            var tspanFor = function (node) {
                var tspan = new tinymce.html.Node('tspan', 1), given = node.attributes || [];
                for (var a = 0; a < given.length; a++) tspan.attr(given[a].name, given[a].value);
                while (node.firstChild) tspan.append(node.firstChild);
                node.replace(tspan);
                return tspan;
            };
            // The attributes of a node of content. A mark of the editor is no part of them.
            var nodeAttributes = function (node) {
                return [].filter.call(node.attributes || [], function (attribute) { return !editorMarkName.test(attribute.name); });
            };
            var breakMark = function (node) { return node.name === 'wbr' && node.attr('data-cama-br') === paragraph_mark; };
            // Moves each br node at the end of an element of the text to the place after that element.
            var breakNodesAfter = function (holder) {
                for (var child = holder.firstChild, next; child; child = next) {
                    next = child.next;
                    if (child.type !== 1 || !(formNode(child) || /^(tspan|textpath|a)$/.test(child.name))) continue;
                    breakNodesAfter(child);
                    // A br element with an attribute has a mark of the editor after it. So the last br element
                    // can stand before such marks, and it goes with them.
                    for (;;) {
                        var br = child.lastChild;
                        while (br && br.type === 1 && (breakMark(br) || lineFeedMark(br))) br = br.prev;
                        if (!br || br.type !== 1 || br.name !== 'br' || br.attr('data-mce-bogus')) break;
                        for (var moving = [], node = br; node; node = node.next) moving.push(node);
                        for (var m = 0, place = child; m < moving.length; m++) {
                            holder.insert(moving[m].remove(), place);
                            place = moving[m];
                        }
                    }
                }
            };
            // Gives each node in that node a number, in the order of the content.
            var numberNodes = function (holder) {
                for (var node = holder.firstChild, count = 0; node;) {
                    node.camaOrder = count++;
                    if (node.firstChild) { node = node.firstChild; continue; }
                    while (node !== holder && !node.next) node = node.parent;
                    node = node === holder ? null : node.next;
                }
            };
            // Gives each child of that svg text element its form. The list gets each element with no form. The
            // steps are those of an insert: the elements that go, the p and div elements, the formats, then the lines.
            var formsInSvgText = function (holder, x, moved, nested) {
                var child, next, own = /^(text|tspan|textpath)$/.test(holder.name) ? (holder.attr('x') || '').replace(/^[\s,]+/, '') : '';
                // The value "shown" tells if text is before the next child in the holder. The test of the
                // elements around the holder runs one time (before).
                var shown = false, before = null, a;
                if (own) x = own.split(/[\s,]+/)[0];
                for (child = holder.firstChild; child; child = next) {
                    next = child.next;
                    if (!movesOut(child)) { shown = shown || nodeShows(child); continue; }
                    withoutLineFeedMarks(child);
                    next = child.next;
                    if (!formNode(child) || !nodeKeepsForm(child)) { moved.push(child.remove()); continue; }
                    nodeLeaves(child, moved);
                    if (!/^(p|div)$/.test(child.name)) { shown = shown || nodeShows(child); continue; }
                    // The content of a p or div element with attributes goes into a span node with them.
                    var given = nodeAttributes(child), end = breakNode();
                    if (given.length) {
                        var wrap = new tinymce.html.Node('span', 1);
                        for (a = 0; a < given.length; a++) wrap.attr(given[a].name, given[a].value);
                        while (child.firstChild) wrap.append(child.firstChild);
                        child.append(wrap);
                    }
                    var first = child.firstChild;
                    if (!shown && before === null) before = nodeShownBefore(holder);
                    if (shown || before) holder.insert(breakNode(), child, true);
                    holder.insert(end, child);
                    child.unwrap();
                    next = first || end;
                }
                for (child = holder.firstChild; child; child = child.next) {
                    if (formNode(child)) {
                        var form = tspanAttribute[child.name];
                        // TinyMCE makes a span element of each strike node after this filter. So a new node
                        // takes the place of such a node.
                        if (child.name === 'strike') child = tspanFor(child);
                        child.name = 'tspan';
                        if (form && !child.attr(form[0])) child.attr(form[0], form[1]);
                    }
                    // An a element of svg is a part of the text. TinyMCE holds the format of a collapsed caret
                    // in an element of its own, and an insert puts its content there.
                    if (child.type === 1 && (/^(tspan|textpath|a)$/.test(child.name) || child.attr('data-mce-type') === 'format-caret')) formsInSvgText(child, x, moved, true);
                }
                // The step above can put a br element at the end of this holder, for a p or div element there.
                // So the br elements at the end of each child go after that child now (breakNodesAfter).
                breakNodesAfter(holder);
                for (child = holder.firstChild; child; child = next) {
                    next = child.next;
                    if (child.type !== 1 || child.name !== 'br' || child.attr('data-mce-bogus')) continue;
                    // A br element at the end of an element in the text has only marks of the editor after it.
                    // The pass of the element around it makes its line.
                    for (var rest = child.next; rest && rest.type === 1 && (breakMark(rest) || lineFeedMark(rest)); rest = rest.next);
                    if (nested && !rest && /^(tspan|textpath|a)$/.test(holder.name)) continue;
                    var line = new tinymce.html.Node('tspan', 1), kept = nodeAttributes(child), shows = false, after;
                    for (a = 0; a < kept.length; a++) line.attr(kept[a].name, kept[a].value);
                    line.attr('x', x);
                    line.attr('dy', '1.2em');
                    // A mark of the editor and a comment are no content of a line. The text of a CDATA section is.
                    while ((after = child.next) && !(after.type === 1 && after.name === 'br')) {
                        if (after.type === 1 ? !lineFeedMark(after) && !breakMark(after) : (after.type === 3 || after.type === 4) ? /[^\t\n\f\r ]/.test(after.value || '') : after.type === 8 && sectionShows(after.value || '')) shows = true;
                        line.append(after);
                    }
                    next = child.next;
                    if (shows) holder.insert(line, child);
                    else while (line.firstChild) holder.insert(line.firstChild, child, true);
                    child.remove();
                }
            };
            editor.on('PreInit', function () {
                endScriptsAsBrowser(editor.schema);
                if (trusted) {
                    editor.serializer.addNodeFilter('text,tspan,textpath', function (nodes) {
                        for (var n = 0, tails = []; n < nodes.length; n++) {
                            var holder = nodes[n], x = '0', up;
                            if (!holder.parent || !notHtml(holder)) continue;
                            // The pass of a text element reads each tspan and textPath element in it.
                            for (up = holder.parent; up && up.type === 1 && (/^(tspan|textpath|a)$/.test(up.name) || formNode(up) || up.attr('data-mce-type') === 'format-caret'); up = up.parent);
                            if (holder.name !== 'text' && up && up.type === 1 && up.name === 'text') continue;
                            // The x value of a line comes from the nearest text, tspan or textPath element that
                            // has one. An element around the text element gives none (lineStart).
                            for (up = holder.parent; holder.name !== 'text' && up && up.type === 1 && /^(tspan|textpath|a)$/.test(up.name); up = up.parent) {
                                var given = up.name === 'a' ? '' : (up.attr('x') || '').replace(/^[\s,]+/, '');
                                if (given) { x = given.split(/[\s,]+/)[0]; break; }
                            }
                            var moved = [], outer = holder, last = null, t;
                            breakNodesAfter(holder);
                            numberNodes(holder);
                            formsInSvgText(holder, x, moved);
                            if (!moved.length) continue;
                            // An element with no form goes after the outer svg or math element, in the order of
                            // the content.
                            moved.sort(function (a, b) { return (a.camaOrder || 0) - (b.camaOrder || 0); });
                            while (outer.parent && outer.parent.type === 1 && notHtml(outer.parent)) outer = outer.parent;
                            for (t = 0; t < tails.length; t++) if (tails[t][0] === outer) last = tails[t];
                            if (!last) tails.push(last = [outer, outer]);
                            for (t = 0; t < moved.length && outer.parent; t++) { outer.parent.insert(moved[t], last[1]); last[1] = moved[t]; }
                        }
                    });
                }
                var serializeGiven = editor.serializer.serialize;
                editor.serializer.serialize = function (node) {
                    var given = [].slice.call(arguments), was = readsCopy;
                    given[0] = copyForSerializer(node, noscriptAsWritten);
                    var owner = given[0] && given[0].ownerDocument;
                    readsCopy = was || !!(owner && !owner.defaultView);
                    try { return serializeGiven.apply(this, given); } finally { readsCopy = was; }
                };
                // TinyMCE serializes a copy of its document that runs no script. That copy writes the text of a
                // noscript element of HTML with character references. TinyMCE writes them as their characters for
                // each noscript element that it parses. In the text of an element of svg such as title, TinyMCE
                // parses no element, and that text grew at each save. So this filter writes the characters there.
                // - The search gives the noscript elements of HTML in that text (scriptsOf, noscripts). It reads
                //   the text after the start tags of the elements around it, from the outer svg or math element.
                // - TinyMCE does the same for all the text of a noscript element of svg, so the filter leaves it.
                // - A plugin can give the schema more elements with raw text in a later PreInit listener, as the
                //   media plugin of TinyMCE does. So the filter gets its names at the init event.
                // - TinyMCE serializes that copy only when the editor has a PreProcess listener, and not for a
                //   read with the no_events option. The template plugin, a default plugin of Camaleon, adds such
                //   a listener. Without the copy, the text has no added character reference, so the filter
                //   leaves it. The serializer can also get a copy from this file (readsCopy).
                editor.on('init', function () {
                    var rawNames = [];
                    tinymce.each(editor.schema.getSpecialElements(), function (pattern, name) { if (name !== 'noscript') rawNames.push(name); });
                    editor.serializer.addNodeFilter(rawNames.join(','), function (nodes, name, args) {
                        if (!readsCopy && ((args && args.no_events) || !editor.hasEventListeners('PreProcess'))) return;
                        for (var n = 0; n < nodes.length; n++) {
                            var text = nodes[n].firstChild, prefix = '', out = '', from = 0;
                            if (!text || text.type !== 3 || !/<noscript/i.test(text.value) || !notHtml(nodes[n])) continue;
                            for (var up = nodes[n]; up && up.type === 1; up = up.parent) {
                                prefix = '<' + up.name + '>' + prefix;
                                if (foreignRoot.test(up.name) && !notHtml(up.parent)) break;
                            }
                            tinymce.each(scriptsOf(prefix + text.value).noscripts, function (content) {
                                var start = content[0] - prefix.length, end = content[1] - prefix.length;
                                if (start < from) return;
                                out += text.value.slice(from, start) + tinymce.html.Entities.decode(text.value.slice(start, end));
                                from = end;
                            });
                            text.value = out + text.value.slice(from);
                        }
                    });
                });
                // In an svg or math element, a plaintext element can be an element of svg or MathML, which an end
                // tag ends. Such an element stays (plainAsPre). The svg or math element can be around the caret,
                // with no element that holds HTML between it and the plaintext element.
                editor.parser.addNodeFilter('plaintext', function (nodes) {
                    for (var n = 0; n < nodes.length; n++) {
                        for (var html = false, around = nodes[n].parent; around && !foreignRoot.test(around.name); around = around.parent) {
                            html = html || (!!around.parent && (svgHoldsHtml.test(around.name) || mathHoldsHtml.test(around.name)));
                        }
                        if (!around && (html || !caretInForeign(caretContext))) nodes[n].name = 'pre';
                    }
                });
            });
            // TinyMCE parses markup that goes in at the caret two times, and the second time with
            // no element around it. So an insert at a caret in a pre element got one space for each
            // group of white space. Lines of pasted code became one line.
            // - For such an insert, the parse function of the editor writes each group of white
            //   space between two tags as a text. That text holds the mark of the editor, and the
            //   parser finds no white space in it. The parse function then puts the white space back.
            // - Markup that holds a block element gets no such texts (linesOfBlocks, below).
            // The spec text-editor-pre-text-paste holds the cases.
            // Each text in the place of white space starts and ends with "_", so that it joins no markup of
            // the author.
            // - TinyMCE reads each letter and digit after "&#" as the number of a character reference. Such
            //   a reference can stand directly before the white space, with no ";". The "_" ends it.
            // - A "-" after "<!-", or before "->", makes the start or the end of a comment.
            var insertMark = '_cama-in-' + paragraph_mark + '-';
            // The letter "f" stands for a line feed at the start of a pasted pre element (feedMark).
            var insertMarked = new RegExp(insertMark + '([sntrf]+)_', 'g'), whiteSpaceGroup = /[ \t\r\n]+/g;
            var letterOf = { ' ': 's', '\n': 'n', '\t': 't', '\r': 'r' }, characterOf = { s: ' ', n: '\n', t: '\t', r: '\r', f: '\n' };
            var feedMark = insertMark + 'f_';
            // In markup, a character reference can give a white-space character, such as "&#10;".
            // The parser of TinyMCE reads such a reference as that character. So a group of white
            // space in markup holds those references too. The text of a document holds none.
            var markupWhiteSpace = /(?:[ \t\r\n]+|&#0*(?:9|10|13|32)(?![0-9]);?|&#[xX]0*(?:9|[aAdD]|20)(?![0-9a-fA-F]);?|&Tab;|&NewLine;)+/g;
            var whiteSpacePart = /&#[xX]([0-9a-fA-F]+);?|&#([0-9]+);?|&(Tab|NewLine);|[ \t\r\n]/g;
            // The start of the text at that place: a whole character reference, or two characters.
            var startOfText = function (text, at) {
                var end = at + 1;
                while (text.charAt(at) === '&' && /[#0-9a-zA-Z]/.test(text.charAt(end))) end++;
                return text.slice(at, end + 1);
            };
            // One letter for each character of the group.
            var lettersOf = function (group) {
                return group.replace(whiteSpacePart, function (part, hex, decimal, name) {
                    var code = hex ? parseInt(hex, 16) : decimal ? parseInt(decimal, 10) : name === 'Tab' ? 9 : name === 'NewLine' ? 10 : part.charCodeAt(0);
                    return letterOf[String.fromCharCode(code)];
                });
            };
            var markGroup = function (group) { return insertMark + lettersOf(group) + '_'; };
            var unmarkGroups = function (text) {
                if (text.indexOf(gapMark) >= 0) text = text.replace(gapRun, ' ');
                if (text.indexOf(insertMark) < 0) return text;
                return text.replace(insertMarked, function (all, letters) {
                    var group = '';
                    for (var c = 0; c < letters.length; c++) group += characterOf[letters.charAt(c)];
                    return group;
                });
            };
            var unmarkTree = function (root) {
                for (var node = root; node; node = node.walk()) {
                    // The editor removed the element between two texts with the mark of a space. One
                    // space stays.
                    if (node.type === 3 && node.value.indexOf(gapMark) === 0 && node.prev && node.prev.type === 3 && / $/.test(node.prev.value)) {
                        node.value = node.value.slice(gapMark.length);
                    }
                    if (typeof node.value === 'string') node.value = unmarkGroups(node.value);
                    for (var i = 0; node.attributes && i < node.attributes.length; i++) {
                        var attribute = node.attributes[i];
                        if (typeof attribute.value === 'string' && attribute.value.indexOf(insertMark) >= 0) {
                            node.attr(attribute.name, unmarkGroups(attribute.value));
                        }
                    }
                }
            };
            // The markup with those texts. Null when the markup holds a block element, or no white
            // space in its text.
            var markForPre = function (markup, rawText) {
                var blocks = editor.schema.getBlockElements(), source = markup + '>';
                var out = '', index = 0, match, changed = false;
                var textTo = function (to) {
                    var text = markup.slice(index, to), written = text.replace(markupWhiteSpace, markGroup);
                    if (written !== text) changed = true;
                    out += written;
                };
                rawText = rawText || editor.schema.getSpecialElements();
                markupToken.lastIndex = 0;
                while ((match = markupToken.exec(source))) {
                    var end = match.index + match[0].length;
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length) break;
                    var name = match[1] && match[1].toLowerCase();
                    // TinyMCE reads a noscript element as a block, and keeps it in a pre element.
                    if (name && name !== 'noscript' && Object.prototype.hasOwnProperty.call(blocks, name)) return null;
                    textTo(match.index);
                    var endTag = name && Object.prototype.hasOwnProperty.call(rawText, name) && rawText[name];
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var closed = endTag.exec(markup);
                        end = markupToken.lastIndex = closed ? closed.index + closed[0].length : markup.length;
                    }
                    out += markup.slice(match.index, end);
                    index = end;
                }
                textTo(markup.length);
                return changed ? out : null;
            };
            // In a pre element, the parser of TinyMCE keeps the white space only to the end tag of
            // an inner white-space element, such as code. After that end tag, each line feed and
            // each indent became one space, at each read and at each save.
            // - For a role that is not trusted, the parse function writes the same texts in each
            //   pre element that holds such an element. The copy for the serializer gets them too.
            // - The editor of a trusted role has this rule in carryNames (shield, below).
            // - markInPre counts the tags, and TinyMCE can read broken markup in another way. So
            //   the tree decides: with such a text outside each white-space element, the editor
            //   parses the markup again without the texts (marksOutside).
            // Null when no pre element of the markup holds an inner white-space element.
            var markInPre = function (markup) {
                if (!/<pre[\s>]/i.test(markup)) return null;
                var whiteSpace = editor.schema.getWhiteSpaceElements(), rawText = editor.schema.getSpecialElements();
                var voidElements = editor.schema.getShortEndedElements();
                // The list "opened" holds the open elements, as the parser of TinyMCE keeps them
                // (openElements, below). The number regionAt is the place of the pre element of
                // the region in that list. An end tag ends the region when it ends that pre
                // element or an element around it.
                var source = markup + '>', match, opened = openElements(), regionAt = -1, region = null, gapFrom = 0, kept = [];
                var endRegion = function (to) {
                    if (gapFrom < to) region.gaps.push([gapFrom, to]);
                    if (region.inner) kept = kept.concat(region.gaps);
                    region = null;
                };
                markupToken.lastIndex = 0;
                while ((match = markupToken.exec(source))) {
                    var end = match.index + match[0].length, name = match[1] && match[1].toLowerCase();
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length) break;
                    if (match[0].charAt(1) === '/') {
                        var closedAt = opened.find(match[0].slice(2, -1).toLowerCase());
                        if (closedAt >= 0) opened.popTo(closedAt);
                        if (region && closedAt >= 0 && closedAt <= regionAt) { endRegion(match.index); continue; }
                    }
                    if (region && gapFrom < match.index) region.gaps.push([gapFrom, match.index]);
                    gapFrom = end;
                    if (!name) continue;
                    var endTag = Object.prototype.hasOwnProperty.call(rawText, name) && rawText[name];
                    var empty = Object.prototype.hasOwnProperty.call(voidElements, name) || /\/$/.test(match[2] || '');
                    if (Object.prototype.hasOwnProperty.call(whiteSpace, name)) {
                        if (region && (endTag || !empty)) region.inner = true;
                        if (!region && name === 'pre' && !empty) {
                            region = { gaps: [], inner: false };
                            regionAt = opened.names.length;
                        }
                    }
                    if (!endTag && !empty) opened.push(name);
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var rawEnd = endTag.exec(markup);
                        gapFrom = markupToken.lastIndex = rawEnd ? rawEnd.index + rawEnd[0].length : markup.length;
                    }
                }
                // TinyMCE ends an element with no end tag at the end of the markup.
                if (region) endRegion(markup.length);
                var out = '', index = 0, changed = false;
                for (var k = 0; k < kept.length; k++) {
                    var text = markup.slice(kept[k][0], kept[k][1]), written = text.replace(markupWhiteSpace, markGroup);
                    if (written !== text) changed = true;
                    out += markup.slice(index, kept[k][0]) + written;
                    index = kept[k][1];
                }
                return changed ? out + markup.slice(index) : null;
            };
            // True when the tree holds such a text outside each white-space element.
            var marksOutside = function (root) {
                var whiteSpace = editor.schema.getWhiteSpaceElements();
                for (var node = root; node; node = node.walk()) {
                    if (node.type !== 3 || node.value.indexOf(insertMark) < 0) continue;
                    var inside = false;
                    for (var up = node.parent; up && !inside; up = up.parent) inside = Object.prototype.hasOwnProperty.call(whiteSpace, up.name);
                    if (!inside) return true;
                }
                return false;
            };
            // TinyMCE cannot put a block element into a pre element: it splits the pre element and
            // puts the blocks between the two parts. Code that is copied from an editor has a div
            // element for each line. So such a paste left the pre element, and lost its indents at
            // a save.
            // - A paste with a block element goes into the pre element as lines. The tags of the
            //   blocks go, and each other tag stays.
            // - An insert by a command keeps the rule of TinyMCE.
            // The spec text-editor-pre-text-paste holds the rules for the lines.
            // The markup of those lines. Null when the markup holds no block element.
            var whiteSpaceAtStart = /^[ \t\r\n]+/, tableCell = /^t[dh]$/;
            // The place where the white space at the end of the text starts. A pattern with "$"
            // can take a time that grows with the square of a long group of white space.
            var endOfText = function (text) {
                var end = text.length;
                while (end > 0 && ' \t\r\n'.indexOf(text.charAt(end - 1)) >= 0) end--;
                return end;
            };
            var linesOfBlocks = function (markup, rawText) {
                var blocks = editor.schema.getBlockElements(), voidElements = editor.schema.getShortEndedElements();
                var source = markup + '>', out = '', index = 0, match, found = false;
                // The line feeds that the next content needs before it, and the line feeds at the
                // end of the content so far. No content so far needs no line feed.
                var need = 0, feeds = 0, started = false;
                // True at the start, and after a tag of a block, a cell tag or a br tag.
                var afterBreak = true;
                // The number of open pre elements of the paste, and true directly after the start
                // tag of one. The number of cells of the table row so far.
                var inPre = 0, afterPreTag = false, cells = 0;
                var newLines = function () {
                    for (; started && feeds < need; feeds++) out += '\n';
                    need = 0;
                };
                var textTo = function (to, beforeBreak) {
                    var text = markup.slice(index, to), group;
                    if (inPre) {
                        if (afterPreTag) text = text.replace(/^(?:\r\n?|\n)/, '');
                    } else {
                        if (afterBreak && (group = whiteSpaceAtStart.exec(text)) && (beforeBreak && group[0] === text || group[0].indexOf('\n') >= 0)) text = text.slice(group[0].length);
                        if (beforeBreak && text.indexOf('\n', endOfText(text)) >= 0) text = text.slice(0, endOfText(text));
                    }
                    if (!text) return;
                    newLines();
                    out += text;
                    // A pattern with "$" can take very long here too (endOfText).
                    var last = 0;
                    while (last < text.length && text.charAt(text.length - 1 - last) === '\n') last++;
                    feeds = last === text.length && started ? feeds + last : last;
                    started = true;
                    afterBreak = false;
                };
                rawText = rawText || editor.schema.getSpecialElements();
                markupToken.lastIndex = 0;
                while ((match = markupToken.exec(source))) {
                    var tag = match[0], end = match.index + tag.length;
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length) break;
                    var name = match[1] ? match[1].toLowerCase() : '';
                    var element = name || (tag.charAt(1) === '/' ? tag.slice(2, -1).toLowerCase() : '');
                    var endTag = name && hasOwn(rawText, name) && rawText[name];
                    var cell = tableCell.test(element), lineBreak = name === 'br';
                    var block = !endTag && !cell && !!element && hasOwn(blocks, element);
                    textTo(match.index, block || cell || lineBreak);
                    afterPreTag = false;
                    if (block) {
                        found = true;
                        need = Math.max(need, element === 'p' ? 2 : 1);
                        if (element === 'tr') cells = 0;
                        if (element === 'pre' && name) { inPre++; afterPreTag = true; }
                        if (element === 'pre' && !name && inPre) inPre--;
                    } else if (cell) {
                        found = true;
                        if (name && cells++ > 0) {
                            need = 0;
                            out += '\t';
                            started = true;
                            feeds = 0;
                        }
                    } else if (lineBreak) {
                        newLines();
                        out += '\n';
                        feeds++;
                        started = true;
                    } else if (!inPre || element !== 'code') {
                        // The paste plugin removes a meta element, so it starts no line. Chrome
                        // puts such an element before each copied selection.
                        if (name && name !== 'meta') newLines();
                        if (isEndPattern(endTag)) {
                            endTag.lastIndex = end;
                            var closed = endTag.exec(markup);
                            end = markupToken.lastIndex = closed ? closed.index + closed[0].length : markup.length;
                        }
                        out += markup.slice(match.index, end);
                        // An element with no end tag, such as img, and raw text are content.
                        if (endTag || (name && name !== 'meta' && hasOwn(voidElements, name))) { started = true; feeds = 0; }
                    }
                    afterBreak = block || cell || lineBreak;
                    index = end;
                }
                textTo(markup.length, true);
                return found ? out : null;
            };
            // The markup for a paste at a caret in a pre element. It holds the lines of the blocks,
            // and then the texts in the place of white space. Null when the markup needs no change.
            var forPrePaste = function (markup, rawText) {
                var lines = linesOfBlocks(markup, rawText), marked = markForPre(lines !== null ? lines : markup, rawText);
                return marked !== null ? marked : lines;
            };
            // The pre element that holds the selection, when the author can edit it. Else null.
            var preOfSelection = function () {
                var range = editor.selection.getRng(), body = editor.getBody();
                var pre = range && editor.dom.getParent(range.startContainer, 'pre', body);
                if (!pre || pre !== editor.dom.getParent(range.endContainer, 'pre', body)) return null;
                return pre.isContentEditable ? pre : null;
            };
            var attributeOfTag = /([\w:\-]+)(?:\s*=\s*(?:"[^"]*"|'[^']*'|[^>\s]+))?/g;
            // What the parser of TinyMCE reads in the markup, with only the first attribute of each name
            // when firstOnly is true.
            var parserEvents = function (markup, firstOnly) {
                var events = [];
                new tinymce.html.SaxParser({
                    validate: false, allow_script_urls: true, allow_conditional_comments: true,
                    comment: function (text) { events.push('comment', text); },
                    cdata: function (text) { events.push('cdata', text); },
                    text: function (text) { events.push('text', text); },
                    pi: function (name, text) { events.push('pi', name, text); },
                    doctype: function (text) { events.push('doctype', text); },
                    end: function (name) { events.push('end', name); },
                    start: function (name, attrs, empty) {
                        var seen = Object.create(null);
                        events.push('start', name, empty ? '1' : '0');
                        for (var i = 0; i < attrs.length; i++) {
                            if (firstOnly && seen[attrs[i].name]) continue;
                            seen[attrs[i].name] = true;
                            events.push(attrs[i].name, attrs[i].value);
                        }
                    }
                }, endScriptsAsBrowser(new tinymce.html.Schema(editor.settings))).parse(markup);
                return events.join('\u0000');
            };
            // True when the attributes of a tag hold the mark of an empty element. For the parser of
            // TinyMCE, the first "/" of the attributes is then their last character.
            var emptyMark = function (attributes) { return attributes.indexOf('/') === attributes.length - 1; };
            var firstInMarkup = function (markup) {
                try {
                    var rawText = endScriptsAsBrowser(new tinymce.html.Schema(editor.settings)).getSpecialElements();
                    var source = markup + '>';
                    // The markup without the later attributes. The number of the try says what a later
                    // attribute leaves in its place.
                    var withoutLater = function (attempt) {
                        var edited = '', index = 0, match;
                        markupToken.lastIndex = 0;
                        while ((match = markupToken.exec(source))) {
                            var name = match[1], tag = match[0], end = match.index + tag.length;
                            // As the parser: a token that needs the added ">" is text.
                            if (end > markup.length) break;
                            if (name && match[2]) {
                                var seen = Object.create(null);
                                // In the first two tries, two spaces take the place of a later attribute. With one
                                // space or none, the parser can end the tag in a value in quotes, or join two
                                // values. When an "=" follows the later attribute, a comma takes its place. With
                                // white space only, the parser gives that "=" to an attribute with no value
                                // before it.
                                var attributes = match[2].replace(attributeOfTag, function (pair, attributeName, offset, whole) {
                                    var key = attributeName.toLowerCase();
                                    if (!seen[key]) { seen[key] = true; return pair; }
                                    if (attempt === 3) return pair.replace(/[^\s"'>\/]/g, ',');
                                    var filler = /^\s*=/.test(whole.slice(offset + pair.length)) ? ' , ' : '  ';
                                    return attempt === 2 ? filler + pair.replace(/[^"']/g, '') : filler;
                                });
                                // A later attribute can hold the "/" that marks an empty element. The changed
                                // tag then gets that mark back. A later attribute can also hold the first "/"
                                // of a tag that is no empty element. A space after the last "/" then keeps
                                // the changed tag open.
                                if (emptyMark(match[2]) && !emptyMark(attributes)) attributes += '/';
                                else if (!emptyMark(match[2]) && emptyMark(attributes)) attributes += ' ';
                                tag = '<' + name + attributes + '>';
                            }
                            var endTag = name && rawText[name.toLowerCase()];
                            if (isEndPattern(endTag)) {
                                endTag.lastIndex = end;
                                var closed = endTag.exec(markup);
                                var contentEnd = closed ? closed.index + closed[0].length : markup.length;
                                tag += markup.slice(end, contentEnd);
                                end = markupToken.lastIndex = contentEnd;
                            }
                            edited += markup.slice(index, match.index) + tag;
                            index = end;
                        }
                        return edited + markup.slice(index);
                    };
                    var edited = withoutLater(1);
                    if (edited === markup) return markup;
                    var events = parserEvents(markup, true);
                    // The parser finds the end of a tag from its white space, its quotes and its ">"
                    // characters. Without a later attribute, a tag can thus end at another place.
                    // - The second try leaves the quote characters of each later attribute in its place.
                    // - The third try keeps the white space, the quotes, each ">" and each "/" of a later
                    //   attribute. A comma takes the place of each other character.
                    for (var attempt = 1; attempt <= 3; attempt++) {
                        if (attempt > 1) edited = withoutLater(attempt);
                        if (events === parserEvents(edited, false)) return edited;
                    }
                    return markup;
                } catch (error) {
                    // The parser of TinyMCE raises an error for some markup, such as a tag with the name
                    // "constructor". The paste plugin then gets the paste as it was.
                    return markup;
                }
            };
            // The test of the paste plugin of TinyMCE 4.9.11 for a mark of Word.
            var wordContent = function (markup) {
                return /<font face="Times New Roman"|class="?Mso|style="[^"]*\bmso-|style='[^'']*\bmso-|w:WordDocument/i.test(markup) ||
                    /class="OutlineElement/.test(markup) || /id="?docs\-internal\-guid\-/.test(markup);
            };
            // The elements of svg and MathML around the caret of a paste (sidesOfCaret). The first steps of a paste
            // read the markup with them, as the insert after them does. Before, a paste with a repeated attribute
            // at a caret in a g element put the next shape into the first one.
            // - A keyboard paste moves the caret into the paste bin of TinyMCE before the paste event. So a
            //   listener keeps those elements at the key, before the listener of the paste plugin.
            // - A second key event can come while the caret is in that bin. The kept value then stays.
            var keyContext = null, inPasteBin = function () { return !!editor.dom.getParent(editor.selection.getRng().startContainer, '#mcepastebin'); };
            editor.on('keydown', function (e) {
                var pasteKey = (tinymce.util.VK.metaKeyPressed(e) && e.keyCode === 86) || (e.shiftKey && e.keyCode === 45);
                if (trusted && pasteKey && editor.schema && !inPasteBin()) keyContext = sidesOfCaret().context;
            }, true);
            var contextOfPaste = function () {
                if (!trusted || !editor.schema) return null;
                return inPasteBin() ? keyContext : sidesOfCaret().context;
            };
            var keepFirstInMarkup = function (written) {
                if (!written) return written;
                written = String(written);
                var word = wordContent(written);
                return inTwoParts(written, contextOfPaste(), function (part, context) {
                    var sides = context && { context: context }, markup = carryNames(part, null, 'texts', false, sides);
                    if (markup === part || word) return firstInMarkup(part);
                    var first = firstInMarkup(markup), restored = restoreNames(first);
                    return first !== markup && carryNames(restored, null, 'texts', false, sides) === first ? restored : part;
                });
            };
            // A browser writes an end tag for each element that it copies, also for a plaintext element. The end
            // tags of the elements around that element can follow, and the comment "<!--EndFragment-->" of the
            // clipboard. The paste plugin removes that comment only after this step. Before, the pre element
            // got all of them as text. So for a paste, the text ends before the last plaintext end tag that only
            // such tags and that comment follow. They stay after the pre element.
            //
            // The search takes the last plaintext end tag first, and then tests only the markup after it. One
            // pattern for both steps took time with the square of the number of such end tags.
            var plaintextEnd = /<\/plaintext[\t\n\f\r ]*>/ig, copyTail = /^(?:[\t\n\f\r ]*(?:<\/[a-z][^<>]*>|<!--EndFragment-->))*[\t\n\f\r ]*$/i;
            var endOfCopy = function (markup) {
                var end, last = null;
                plaintextEnd.lastIndex = 0;
                while ((end = plaintextEnd.exec(markup))) last = end;
                if (!last) return null;
                var tail = markup.slice(last.index + last[0].length);
                return copyTail.test(tail) ? [markup.slice(0, last.index), tail] : null;
            };
            // At a caret in an element of svg or MathML, the step reads the paste in the elements around the caret.
            // Before, a pasted plaintext element of svg became a pre element after the svg element.
            var plainOfPaste = function (markup) {
                var outer = caretContext;
                caretContext = contextOfPaste();
                try { return plainOfCaret(markup); } finally { caretContext = outer; }
            };
            var plainOfCaret = function (markup) {
                var copied = typeof markup === 'string' && plainStart.test(markup) ? endOfCopy(markup) : null;
                if (!copied) return plainAsPre(markup);
                var stored = plainAsPre(copied[0]);
                return stored === copied[0] ? markup : stored + copied[1];
            };
            editor.on('paste', function (e) {
                var data = e.clipboardData;
                if (!editor.plugins.paste || !data || !data.getData) return;
                e.clipboardData = {
                    types: data.types, items: data.items, files: data.files,
                    getData: function (type) {
                        var value = data.getData(type);
                        // The paste plugin reads markup with only p, div, span and br tags as plain
                        // text, before the PastePreProcess event. So that markup gets each character
                        // reference here in the form that a browser reads (sameReferences, below).
                        return /^text\/html$/i.test(type) ? sameReferences(keepFirstInMarkup(plainOfPaste(value))) : value;
                    }
                };
            }, true);
            editor.on('PreInit', function () {
                var clipboard = editor.plugins.paste && editor.plugins.paste.clipboard;
                if (!clipboard) return;
                var pasteHtml = clipboard.pasteHtml;
                clipboard.pasteHtml = function (html, internal) {
                    return pasteHtml.call(this, keepFirstInMarkup(plainOfPaste(html)), internal);
                };
            });

            // TinyMCE reads some character references in another way than a browser.
            // - It reads a name with no ";", such as "&amp" before a space, as text.
            // - It reads all letters and digits after "&#" as one number, so "&#8217s" loses its "s".
            // - It reads "&ltp;" in an attribute value as "<p;".
            // So a save stored another value than the one that the page showed. The parse function of
            // the editor thus gives its markup to sameReferences first. sameReferences writes such a
            // reference again in a form that TinyMCE and a browser read in the same way.
            // - An inert document reads each attribute value and each text between two tags, as a
            //   browser reads it. That document runs no script and loads no file.
            // - sameReferences changes only an attribute value or a text that TinyMCE reads in another
            //   way. It writes no other markup again.
            // - It keeps its change only when the parser of TinyMCE reads the same tags and the same
            //   attribute names in the changed markup.
            // - TinyMCE reads no reference in the content of a raw text element, which is also a video
            //   element in the editor. sameReferences does not change that content.
            // - An editor of a page with its own setup reads a reference as TinyMCE does. So the save
            //   scan still refuses the references that make a script URL or a tag in that way.
            var inertDocument = document.implementation.createHTMLDocument('');
            var valueReader = inertDocument.createElement('div'), textReader = inertDocument.createElement('textarea');
            var referenceToken = new RegExp(markupToken.source, 'g');
            // As the parser of TinyMCE reads the attributes of a tag. A name can have no value.
            var valueOfTag = /([\w:\-]+)(?:(\s*=\s*)("[^"]*"|'[^']*'|[^>\s]+))?/g;
            // Finds a "&" that starts none of these five references. TinyMCE and a browser read each
            // of the five in the same way, so a text with no other "&" needs no check.
            var otherReference = /&(?!(?:amp|lt|gt|quot|nbsp);)/;
            var lineEnd = /\r\n?/g, nul = String.fromCharCode(0), noBreakSpace = String.fromCharCode(160);
            // The value in a form that TinyMCE and a browser read in the same way. The form has no
            // quote and no "/", so it changes no other part of a tag.
            var writtenAgain = function (value) {
                return value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
                    .replace(/"/g, '&quot;').replace(/'/g, '&#39;').replace(/\//g, '&#47;')
                    .split(noBreakSpace).join('&nbsp;');
            };
            // True when TinyMCE reads the text as the browser read it. TinyMCE writes each line end to
            // the document of the editor as a character, and that document reads it as a line feed.
            // So both readings get that form first. A carriage return that "&#13;" gives is thus no
            // difference. A save stores that carriage return as a line feed in an attribute value and
            // in a pre element (a limit of TinyMCE).
            var lineFeeds = function (text) { return text.replace(lineEnd, '\n'); };
            var sameReading = function (read, text) {
                return lineFeeds(read) === lineFeeds(tinymce.html.Entities.decode(text));
            };
            // The names and the tags that the parser of TinyMCE reads, without the values and the text.
            var parserShape = function (markup) {
                var shape = [];
                new tinymce.html.SaxParser({
                    validate: false, allow_script_urls: true, allow_conditional_comments: true,
                    comment: function (text) { shape.push('comment', text); },
                    cdata: function (text) { shape.push('cdata', text); },
                    text: function (text, raw) { shape.push(raw ? 'raw' + text : 'text'); },
                    pi: function (name, text) { shape.push('pi', name, text); },
                    doctype: function (text) { shape.push('doctype', text); },
                    end: function (name) { shape.push('end', name); },
                    start: function (name, attrs, empty) {
                        shape.push('start', name, empty ? '1' : '0');
                        for (var i = 0; i < attrs.length; i++) shape.push(attrs[i].name);
                    }
                }, editor.schema).parse(markup);
                return shape.join(nul);
            };
            var sameReferences = function (markup) {
                if (typeof markup !== 'string' || markup.indexOf('&') < 0) return markup;
                try {
                    var rawText = editor.schema.getSpecialElements();
                    var values = Object.create(null), texts = Object.create(null);
                    // An attribute value that TinyMCE reads in another way gets double quotes and the
                    // value that a browser reads.
                    var sameValue = function (pair, attributeName, equals, source) {
                        if (!source || !otherReference.test(source)) return pair;
                        if (!(source in values)) {
                            var quote = source.charAt(0);
                            var quoted = source.length > 1 && (quote === '"' || quote === "'") && source.slice(-1) === quote;
                            valueReader.innerHTML = '<i a=' + source + '>';
                            var element = valueReader.firstChild, read = null;
                            if (element && valueReader.childNodes.length === 1 && element.nodeName === 'I' &&
                                element.attributes.length === 1 && element.attributes[0].name === 'a') {
                                read = element.getAttribute('a');
                            }
                            values[source] = read === null || sameReading(read, quoted ? source.slice(1, -1) : source) ?
                                source : '"' + writtenAgain(read) + '"';
                        }
                        return attributeName + equals + values[source];
                    };
                    // A text that TinyMCE reads in another way becomes the text that a browser reads.
                    // - TinyMCE reads each "<" of such a text as a character, so the textarea gets it
                    //   as a reference and reads no tag.
                    // - A browser reads "&#0;" as U+FFFD. TinyMCE reads U+0000, which the document of
                    //   the editor drops in the text of a paragraph. So such a text gets U+FFFD.
                    // - A text can also hold the character U+0000 itself. What a browser reads there
                    //   depends on the element, and a textarea reads U+FFFD. So that character stays
                    //   as written, and the textarea reads each part between two of them alone. No
                    //   reference has that character in it.
                    var samePart = function (part) {
                        if (!otherReference.test(part)) return part;
                        textReader.innerHTML = part.replace(/</g, '&lt;');
                        var read = textReader.textContent;
                        return sameReading(read, part) ? part : writtenAgain(read);
                    };
                    var sameText = function (text) {
                        if (!otherReference.test(text)) return text;
                        if (!(text in texts)) {
                            var parts = text.split(nul);
                            for (var i = 0; i < parts.length; i++) parts[i] = samePart(parts[i]);
                            texts[text] = parts.join(nul);
                        }
                        return texts[text];
                    };
                    var source = markup + '>', edited = '', index = 0, rest = markup.length, match;
                    referenceToken.lastIndex = 0;
                    while ((match = referenceToken.exec(source))) {
                        var name = match[1], tag = match[0], end = match.index + tag.length;
                        // A token that needs the added ">" is the last one. The parser reads such a
                        // start tag as text, and each other such token as that token. The markup
                        // from that token on stays as written.
                        if (end > markup.length) { rest = match.index; break; }
                        if (name && match[2] && match[2].indexOf('&') >= 0) {
                            var attributes = match[2].replace(valueOfTag, sameValue);
                            // A value with no quotes can hold the "/" that marks an empty element for
                            // TinyMCE. The changed tag then gets that mark back. A changed value can
                            // also lose the first "/" of a tag that is no empty element. A space after
                            // the last "/" then keeps the changed tag open.
                            if (emptyMark(match[2]) && !emptyMark(attributes)) attributes += '/';
                            else if (!emptyMark(match[2]) && emptyMark(attributes)) attributes += ' ';
                            tag = '<' + name + attributes + '>';
                        }
                        edited += sameText(markup.slice(index, match.index)) + tag;
                        var endTag = name && rawText[name.toLowerCase()];
                        if (isEndPattern(endTag)) {
                            endTag.lastIndex = end;
                            var closed = endTag.exec(markup);
                            var contentEnd = closed ? closed.index + closed[0].length : markup.length;
                            edited += markup.slice(end, contentEnd);
                            end = referenceToken.lastIndex = contentEnd;
                        }
                        index = end;
                    }
                    edited += sameText(markup.slice(index, rest)) + markup.slice(rest);
                    return edited !== markup && parserShape(edited) === parserShape(markup) ? edited : markup;
                } catch (error) {
                    // The parser of TinyMCE raises an error for some markup, such as a tag with the name
                    // "constructor". TinyMCE then gets the markup as it was.
                    return markup;
                }
            };

            // The save scan lets some roles store markup that can run. The page says so with a
            // data-cama-paste-keep attribute around the field, and the admin layout says so for
            // an administrator (docs/security/permissions.md).
            var trusted = (window.tinymce_global_settings && tinymce_global_settings.paste_keep === true) ||
                $(editor.getElement()).closest('[data-cama-paste-keep="true"]').length > 0;

            var hasOwn = function (map, name) { return Object.prototype.hasOwnProperty.call(map, name); };
            // The namespace that a browser gives each element of markup: HTML, SVG or MathML. In an
            // svg or math element, a "/" directly before the end of a start tag ends the element.
            // For an HTML element, a browser ignores that "/". A part of an svg or math element
            // can hold HTML, such as a foreignObject element. A browser also moves some HTML
            // elements out of an svg or math element, such as a div element (breaksOut).
            // - "of" gives the namespace of the element that a start tag makes: html, svg or math.
            //   "open" adds an element that can have content, and "end" reads an end tag.
            // - The list holds the open elements from the first svg or math element. Outside such
            //   an element, the list is empty.
            // - An end tag of an element of svg or MathML ends the nearest open element with its name.
            //   An end tag of an element of HTML follows the scope rules of a browser (endIn). As for a
            //   browser, an end tag in HTML content does not end an element outside that content.
            var svgHoldsHtml = /^(foreignobject|desc|title)$/, mathHoldsHtml = /^(mi|mo|mn|ms|mtext)$/;
            var htmlEncoding = /^(text\/html|application\/xhtml\+xml)$/i;
            var breaksOut = /^(b|big|blockquote|body|br|center|code|dd|div|dl|dt|em|embed|h[1-6]|head|hr|i|img|li|listing|menu|meta|nobr|ol|p|pre|ruby|s|small|span|strong|strike|sub|sup|table|tt|u|ul|var)$/;
            // A font element with one of these attributes is such an HTML element too.
            var fontBreaksOut = /^(color|face|size)$/, encodingName = /^encoding$/;
            // The value of the first attribute of a start tag whose name matches the pattern, as a
            // browser reads the tag. Null with no such attribute. So text in the value of another
            // attribute is no attribute.
            var attributeOfStartTag = function (tag, pattern) {
                var at = 1, space = /[\t\n\f\r ]/, nameEnd = /[\t\n\f\r \/>=]/;
                while (at < tag.length && !/[\t\n\f\r \/>]/.test(tag.charAt(at))) at++;
                for (;;) {
                    while (at < tag.length && (space.test(tag.charAt(at)) || tag.charAt(at) === '/')) at++;
                    if (at >= tag.length || tag.charAt(at) === '>') return null;
                    var start = at++, value = '';
                    while (at < tag.length && !nameEnd.test(tag.charAt(at))) at++;
                    var name = tag.slice(start, at).toLowerCase();
                    while (at < tag.length && space.test(tag.charAt(at))) at++;
                    if (tag.charAt(at) === '=') {
                        for (at++; at < tag.length && space.test(tag.charAt(at)); at++);
                        var quote = tag.charAt(at);
                        if (quote === '"' || quote === "'") {
                            var end = tag.indexOf(quote, at + 1);
                            value = tag.slice(at + 1, end < 0 ? tag.length : end);
                            at = end < 0 ? tag.length : end + 1;
                        } else {
                            var valueStart = at;
                            while (at < tag.length && !space.test(tag.charAt(at)) && tag.charAt(at) !== '>') at++;
                            value = tag.slice(valueStart, at);
                        }
                    }
                    if (pattern.test(name)) return value;
                }
            };
            // True when a browser reads the element as an SVG or a MathML element.
            var notHtml = function (node) {
                var chain = [], space = 'html', n;
                for (n = node; n && n.type === 1; n = n.parent) chain.push(n);
                for (var i = chain.length - 1; i >= 0; i--) {
                    var element = chain[i], name = element.name, parent = chain[i + 1];
                    // True when a browser reads the start tag of this element as HTML. Else the
                    // element takes the namespace of its parent, also an svg or a math element.
                    var html = space === 'html' || breaksOut.test(name) || (name === 'font' &&
                        (element.attr('color') !== undefined || element.attr('face') !== undefined || element.attr('size') !== undefined));
                    if (!html && space === 'svg') html = svgHoldsHtml.test(parent.name);
                    if (!html && space === 'math') {
                        html = (mathHoldsHtml.test(parent.name) && name !== 'mglyph' && name !== 'malignmark') ||
                            (parent.name === 'annotation-xml' && (name === 'svg' || htmlEncoding.test(parent.attr('encoding') || '')));
                    }
                    if (html) space = name === 'svg' || name === 'math' ? name : 'html';
                }
                return space !== 'html';
            };
            // The namespace of each open element of a source, as a browser reads it.
            // - An end tag of an HTML element around an svg or math element can end that element too, as in
            //   "<div><svg></div>". So with "tracks", the object also keeps the open elements of HTML outside
            //   each svg and math element. It opens and ends them with rules of a browser (startsIn, opensIn,
            //   endedIn, endIn).
            // - The same rules serve the elements of HTML in an element that holds HTML, such as foreignObject
            //   (within). There, "<p>a<ul>" ends the p element, and the end tag of the foreignObject element
            //   then ends that element.
            // - A caller gives "tracks" for a source that can hold an svg or math element. A caller that reads
            //   the tokens of TinyMCE tests foreignName: TinyMCE also ends a tag name at a no-break space.
            //   The search of scriptsOf reads the tokens of a browser, and tests foreignStart.
            // - scriptsOf and withoutNoscript also give "tracks" for a source with a template element and a col
            //   start tag. Such a template element can ignore a start tag (ignores).
            // - A browser sets how a template element reads a table part at the first start tag in that
            //   element. The object keeps that value for each open template element (modesOf).
            // - A browser can open a formatting element, such as b, again after another tag ended it. The end
            //   tag of that element then ends an svg element in it. So the object keeps the list of those
            //   elements as a browser does (active, reopens, adopts).
            //   A browser opens them again at text too. So each caller gives the object the text between two
            //   tags (between).
            // - Limit: the object has only the rules of a browser that these functions name.
            // - Limit: past maxOpenElements elements outside, the object keeps that list no longer (past). The
            //   same applies when its searches read more than maxOutsideWork elements. An end tag of an
            //   element outside then ends no svg or math element, and the rules serve no list.
            var foreignName = /<(?:svg|math)/i;
            // An element of the inert document that reads the start tag of a formatting element (keyOf).
            var tagReader = inertDocument.createElement('div');
            // In one of these elements, white space opens no formatting element again (between).
            var tableNode = /^(table|tbody|tfoot|thead|tr|colgroup)$/;
            var namespaces = function (tracks) {
                // count: the number of open elements of each name. An end tag with no open element
                // of its name then needs no search of the list.
                var open = [], count = Object.create(null), stops = 0, outside = tracks ? openElements() : null, past = false, work = 0;
                // The number of the first open elements that no tag of the source ends (keep).
                var floor = 0;
                // The list "names" holds the name of each element of HTML in "open", and holderName or
                // foreignEntry for each other one. The object "htmlCount" holds the number of open elements of
                // HTML of each name.
                var names = [], htmlCount = Object.create(null);
                var selfClosing = tracks ? editor.schema.getSelfClosingElements() : null;
                // Each open element has a number: "ids" for the list outside, and "id" for an entry of "open". The
                // list "active" holds the formatting elements that a browser can open again, by that number. A
                // null in it is a marker: a browser opens no element again that stands before the last marker.
                var lastId = 0, openIds = Object.create(null), ids = [], active = [], quiet = false;
                // Takes the elements after the last marker off "active", and that marker.
                var unmark = function () { while (active.length && active.pop() !== null); };
                // A browser does that when a cell or a caption ends. The end tag of a template element does it
                // one time for all the elements that it ends (quiet).
                var gone = function (name, id) {
                    delete openIds[id];
                    if (!quiet && /^(td|th|caption)$/.test(name)) unmark();
                };
                if (outside) {
                    var base = { push: outside.push, popTo: outside.popTo, remove: outside.remove, insert: outside.insert };
                    outside.id = function (index) { return ids[index]; };
                    outside.push = function (name, id) {
                        base.push(name);
                        ids.length = outside.names.length - 1;
                        openIds[ids[ids.length] = id || ++lastId] = true;
                    };
                    outside.popTo = function (index) {
                        for (var p = ids.length - 1; p >= index; p--) gone(outside.names[p], ids[p]);
                        base.popTo(index);
                        ids.length = Math.min(ids.length, index);
                    };
                    outside.remove = function (index) {
                        delete openIds[ids[index]];
                        base.remove(index);
                        ids.splice(index, 1);
                    };
                    outside.insert = function (index, name, id) {
                        base.insert(index, name);
                        ids.splice(index, 0, id);
                        openIds[id] = true;
                    };
                }
                var drop = function () {
                    var entry = open.pop();
                    entry.ended = true;
                    names.pop();
                    count[entry.name]--;
                    if (entry.space === 'html') htmlCount[entry.name]--;
                    if (entry.stop) stops--;
                    gone(entry.space === 'html' ? entry.name : '', entry.id);
                };
                // True when a browser reads the start tag of the element in that entry as HTML.
                var holdsHtml = function (entry, element) {
                    if (entry.space === 'html' || entry.html) return true;
                    if (entry.space !== 'math') return false;
                    return (entry.text && element !== 'mglyph' && element !== 'malignmark') || (entry.name === 'annotation-xml' && element === 'svg');
                };
                // Adds an element to the list of the svg or math element.
                var enter = function (entry) {
                    var html = entry.space === 'html';
                    entry.stop = holdsHtml(entry, '') || (entry.space === 'math' && entry.name === 'annotation-xml');
                    count[entry.name] = (count[entry.name] || 0) + 1;
                    if (html) htmlCount[entry.name] = (htmlCount[entry.name] || 0) + 1;
                    if (entry.stop) stops++;
                    openIds[entry.id = entry.id || ++lastId] = true;
                    open.push(entry);
                    names.push(html ? entry.name : entry.stop ? holderName : foreignEntry);
                };
                // Ends each element, as an end tag of an HTML element around the svg or math element does.
                var leave = function () { while (open.length > floor) drop(); };
                // The list of the svg or math element, with the methods of the list outside (openElements). It
                // finds and adds only elements of HTML.
                var within = {
                    names: names,
                    has: function (name) { return htmlCount[name] > 0; },
                    count: function (name) { return htmlCount[name] || 0; },
                    find: function (name) { return htmlCount[name] ? names.lastIndexOf(name) : -1; },
                    id: function (index) { return open[index].id; },
                    remove: function (index) {
                        var entry = open.splice(index, 1)[0];
                        names.splice(index, 1);
                        count[entry.name]--;
                        htmlCount[entry.name]--;
                        stops--;
                        delete openIds[entry.id];
                    },
                    insert: function (index, name, id) {
                        open.splice(index, 0, { name: name, space: 'html', text: false, html: false, stop: true, id: id });
                        names.splice(index, 0, name);
                        count[name] = (count[name] || 0) + 1;
                        htmlCount[name] = (htmlCount[name] || 0) + 1;
                        stops++;
                        openIds[id] = true;
                    },
                    popTo: function (index) { while (open.length > index) drop(); },
                    push: function (name, id) {
                        if (hasOwn(selfClosing, name) && names[names.length - 1] === name) drop();
                        enter({ name: name, space: 'html', text: false, html: false, id: id });
                    }
                };
                // The place of the element of the list that an end tag of that name ends, or -1. As for a browser, a
                // scope element of that name stops the search (scopeOf). That rule serves an end tag of
                // endsInScope, of a formatting element and of a form element. For each other end tag, a special
                // element stops the search. With a template element open, Chrome reads a form end tag as each
                // other end tag.
                var endedIn = function (list, name, other) {
                    var heading = /^h[1-6]$/.test(name);
                    var stop = !other && (endsInScope.test(name) || formatting.test(name) || (name === 'form' && !inTemplate())) ? scopeOf(name) : special;
                    if (!heading && !list.has(name)) return -1;
                    for (var n = list.names.length - 1, found = -1; n >= 0; n--) {
                        if (list.names[n] === name || (heading && /^h[1-6]$/.test(list.names[n]))) found = n;
                        if (found >= 0 || stop.test(list.names[n])) break;
                    }
                    work += list.names.length - n;
                    return found;
                };
                // Ends the element of the list at that place, as an end tag of that name does.
                var endIn = function (list, name, at) {
                    // A browser takes a form element off its list alone. The elements in it stay open. Before that, it
                    // ends each element on top that has an optional end tag, such as a p element. With an svg element
                    // on top of the list outside, the element on top has no optional end tag.
                    if (name === 'form' && !inTemplate()) {
                        if (list === within || !open.length) endsOnTopOf(list, '');
                        list.remove(at);
                        // Chrome then also reads the tag as each other end tag. So the tag also ends a form element around
                        // the first one, with the elements in it, when no special element is between the two.
                        var around = endedIn(list, name, true);
                        if (around < 0) return;
                        if (list === outside) leave();
                        return list.popTo(around);
                    }
                    list.popTo(at);
                    // A browser then takes the elements after the last marker off its list of formatting elements.
                    if (/^(applet|marquee|object|template)$/.test(name)) unmark();
                };
                // Opens each formatting element again that a browser opens again. Those are the elements at the
                // end of "active" that are not open, after the last marker and the last open element.
                var reopens = function (list) {
                    var last = active.length - 1, from = last;
                    if (last < 0 || active[last] === null || openIds[active[last].id]) return;
                    while (from > 0 && active[from - 1] !== null && !openIds[active[from - 1].id]) from--;
                    work += last - from + 1;
                    for (; from <= last; from++) list.push(active[from].name, active[from].id = ++lastId);
                };
                // The attributes of a start tag in one String, as a browser reads them. The inert document reads the
                // tag, so "<b a=1>" and "<b A='1'>" give the same String. Each read counts as work.
                var keys = Object.create(null);
                var keyOf = function (tag) {
                    if (tag in keys) return keys[tag];
                    work += 10;
                    tagReader.innerHTML = tag;
                    var element = tagReader.firstChild, pairs = [];
                    for (var a = 0; element && element.attributes && a < element.attributes.length; a++) {
                        pairs.push(element.attributes[a].name + '\u0000' + element.attributes[a].value);
                    }
                    tagReader.innerHTML = '';
                    return (keys[tag] = pairs.sort().join('\u0001'));
                };
                // Adds a formatting element to "active". As a browser, the list keeps a maximum of three elements
                // with the same name and the same attributes after the last marker.
                var remembers = function (name, tag, id) {
                    var key = keyOf(tag);
                    for (var i = active.length - 1, same = 0, first = -1; i >= 0 && active[i] !== null; i--) {
                        if (active[i].name !== name || active[i].key !== key) continue;
                        same++;
                        first = i;
                    }
                    work += active.length - i;
                    if (same >= 3) active.splice(first, 1);
                    active.push({ name: name, key: key, id: id });
                };
                // The list and the place of the open element with that number, or null.
                var placeOf = function (id) {
                    for (var at = open.length - 1; at >= 0 && open[at].id !== id; at--);
                    if (at >= 0) return { list: within, at: at };
                    at = ids.lastIndexOf(id);
                    return at < 0 ? null : { list: outside, at: at };
                };
                var activeAt = function (id) {
                    for (var k = active.length - 1; k >= 0 && (active[k] === null || active[k].id !== id); k--);
                    return k;
                };
                // Ends a formatting element as a browser ends it at the end tag of that name, or at an a or nobr
                // start tag. The result is false when "active" holds no element of that name after the last marker.
                // - Without a special element in the formatting element, the tag ends that element with its content.
                // - With one, the formatting element moves into the first special element. The elements between
                //   the two stay open when "active" holds them, three of them at most. Then the same steps apply
                //   again, eight times at most.
                // - The tag ends nothing when a scope element stands on top of the formatting element.
                // - First, a browser reads the current element. When that element has the name and "active" does not
                //   hold it, the tag ends only that element.
                var adopts = function (name) {
                    var current = open.length ? within : outside, top = current.names.length - 1;
                    if (top >= 0 && current.names[top] === name) {
                        work += active.length;
                        if (activeAt(current.id(top)) < 0) {
                            current.popTo(top);
                            return true;
                        }
                    }
                    for (var round = 0; round < 8; round++) {
                        for (var index = active.length - 1; index >= 0 && active[index] !== null && active[index].name !== name; index--);
                        work += active.length - index;
                        if (index < 0 || active[index] === null) return round > 0;
                        var entry = active[index], place = placeOf(entry.id), n, block = -1;
                        if (!place) {
                            active.splice(index, 1);
                            return true;
                        }
                        var list = place.list, at = place.at, names = list.names;
                        work += names.length - at;
                        if (list === outside && stops > 0) return true;
                        for (n = names.length - 1; n > at; n--) if (scopes.test(names[n])) return true;
                        for (n = at + 1; n < names.length && block < 0; n++) if (special.test(names[n])) block = n;
                        if (block < 0) {
                            if (list === outside) leave();
                            list.popTo(at);
                            if ((index = active.indexOf(entry)) >= 0) active.splice(index, 1);
                            return true;
                        }
                        var bookmark = index, kept = false, seen = 0;
                        for (n = block - 1; n > at; n--) {
                            var k = activeAt(list.id(n));
                            if (++seen > 3 && k >= 0) {
                                active.splice(k, 1);
                                if (k < bookmark) bookmark--;
                                k = -1;
                            }
                            if (k < 0) {
                                list.remove(n);
                                block--;
                            } else if (!kept) {
                                bookmark = k + 1;
                                kept = true;
                            }
                        }
                        index = active.indexOf(entry);
                        active.splice(index, 1);
                        active.splice(index < bookmark ? bookmark - 1 : bookmark, 0, entry);
                        list.remove(at);
                        list.insert(block, name, entry.id = ++lastId);
                    }
                    return true;
                };
                // How each open template element of a list reads a table part, as a browser keeps it. The first
                // start tag in the element sets that value (modeOfTag):
                // - 'table' for a row group, a caption or a colgroup tag, and 'columns' for a col tag.
                // - 'rows' for a tr tag, 'row' for a cell tag, and 'body' for each other tag.
                // Before that tag, the value is ''. A start tag of templateHead sets no value.
                var modesOutside = [], modesWithin = [], inForm = false, formLevel = 0;
                var inTemplate = function () { return outside.has('template') || within.has('template'); };
                // The number of the open form elements. The form start tag that is in effect opened the element at
                // the place formLevel of them. That element is open while their number is not below that place.
                var forms = function () { return (outside ? outside.count('form') : 0) + within.count('form'); };
                // The list whose table or template element decides how a browser reads a start tag. Without such an
                // element in the svg element, that is the list outside.
                var tablesOf = function () { return open.length && (within.has('table') || within.has('template')) ? within : outside; };
                var modesOf = function (list) {
                    var modes = list === within ? modesWithin : modesOutside, templates = list.count('template');
                    while (modes.length > templates) modes.pop();
                    while (modes.length < templates) modes.push('');
                    return modes;
                };
                var modeOfTag = function (name) {
                    if (name === 'col') return 'columns';
                    if (name === 'tr') return 'rows';
                    return name === 'td' || name === 'th' ? 'row' : tableParts.test(name) && name !== 'table' ? 'table' : 'body';
                };
                // True when the element on top of the list is a template element that reads only col and
                // template start tags.
                var inColumns = function (list) {
                    var modes = modesOf(list);
                    return list.names[list.names.length - 1] === 'template' && modes[modes.length - 1] === 'columns';
                };
                // What the start tag of a table part does in the nearest table or template element of the list.
                // The result has the place from which the tag ends the elements (to). It has the tbody and tr
                // elements that a browser adds for the tag (adds). It tells if the tag opens its element (opens).
                // The result is null when a browser ignores the tag.
                // - A template element of the value 'rows' holds rows with no row group. There, the tag of a row
                //   group, a caption or a colgroup only ends an open row.
                // - A template element of the value 'row' holds cells with no row. There, each other tag of a
                //   table part only ends an open cell.
                var partIn = function (list, name) {
                    if (!tableParts.test(name) || name === 'table') return null;
                    var names = list.names, tableAt = list.find('table'), templateAt = list.find('template'), table = Math.max(tableAt, templateAt);
                    work += (tableAt < 0 ? 0 : names.length - tableAt) + (templateAt < 0 ? 0 : names.length - templateAt);
                    if (table < 0) return null;
                    var mode = names[table] === 'table' ? 'table' : modesOf(list)[list.count('template') - 1];
                    var cell = name === 'td' || name === 'th', inRow = cell || name === 'tr', adds = [];
                    if (mode === 'row') return cell || /^t[dh]$/.test(names[table + 1]) ? { to: table + 1, adds: adds, opens: cell } : null;
                    if (mode !== 'table' && mode !== 'rows') return null;
                    var group = /^(tbody|thead|tfoot)$/.test(names[table + 1]) ? table + 1 : table;
                    var row = names[group + 1] === 'tr' ? group + 1 : -1;
                    if (!inRow && mode === 'rows') return row < 0 ? null : { to: row, adds: adds, opens: false };
                    if (!inRow) return { to: table + 1, adds: adds, opens: true };
                    if (mode === 'table' && group === table && row < 0) adds.push('tbody');
                    if (cell && row < 0) adds.push('tr');
                    return { to: row < 0 ? group + 1 : name === 'tr' ? row : row + 1, adds: adds, opens: true };
                };
                // What a table start tag does in the list, as a browser reads it:
                // - In a cell or a caption, and with no table around it, the tag opens a table (opensTable).
                // - In a table outside a cell and a caption, the tag first ends that table. The result is then
                //   the place of that table.
                // - A template element that holds table parts with no table ignores the tag (ignoresTable).
                var opensTable = -1, ignoresTable = -2;
                var tableStartIn = function (list) {
                    var names = list.names, result = opensTable;
                    for (var n = names.length - 1; n >= 0 && !/^(td|th|caption)$/.test(names[n]); n--) {
                        if (names[n] !== 'table' && names[n] !== 'template') continue;
                        var mode = names[n] === 'template' ? modesOf(list)[list.count('template') - 1] : '';
                        result = names[n] === 'table' ? n : /^(table|rows|row)$/.test(mode) ? ignoresTable : opensTable;
                        break;
                    }
                    work += names.length - n;
                    return result;
                };
                // In a template element with no table, a table end tag ends an open row, row group or caption.
                // The result is the place of that element, or -1. In a cell, a browser ignores that tag.
                var partsEndIn = function (list) {
                    var names = list.names, found = -1, cell = false;
                    for (var n = names.length - 1; n >= 0 && !cell && !inTable.test(names[n]); n--) {
                        cell = names[n] === 'td' || names[n] === 'th';
                        if (/^(tr|tbody|thead|tfoot|caption)$/.test(names[n])) found = n;
                    }
                    work += names.length - n;
                    return !cell && n >= 0 && names[n] === 'template' ? found : -1;
                };
                // Ends each element on top of the list that has an optional end tag, up to an element of the
                // name "kept".
                var endsOnTopOf = function (list, kept) {
                    var names = list.names;
                    while (names.length && endedOnTop.test(names[names.length - 1]) && names[names.length - 1] !== kept) list.popTo(names.length - 1);
                };
                // True when an element of that name is open, with no scope element on top of it.
                var inScope = function (list, name) {
                    for (var n = list.has(name) ? list.names.length - 1 : -1; n >= 0 && list.names[n] !== name && !scopes.test(list.names[n]); n--);
                    work += n < 0 ? 0 : list.names.length - n;
                    return n >= 0 && list.names[n] === name;
                };
                // What a start tag that a browser reads as HTML does before it opens an element.
                var startsIn = function (list, name) {
                    var names = list.names, modes = modesOf(list), top = names.length - 1, at;
                    // In a colgroup element, a start tag that is no col or template start tag ends that element.
                    if (names[top] === 'colgroup' && name !== 'col' && name !== 'template') list.popTo(top--);
                    if (names[top] === 'template' && modes[modes.length - 1] === '' && !templateHead.test(name)) modes[modes.length - 1] = modeOfTag(name);
                    // An input start tag ends an open select element.
                    if (name === 'input' && (at = endedIn(list, 'select')) >= 0) list.popTo(at);
                    // An hr start tag ends an open p element. In a select element, it also ends each element on
                    // top that has an optional end tag.
                    if (name === 'hr') {
                        if ((at = endedIn(list, 'p')) >= 0) list.popTo(at);
                        if (endedIn(list, 'select') >= 0) endsOnTopOf(list, '');
                    }
                    // An xmp start tag ends an open p element too. Most callers open no element with raw text (opensIn).
                    if (name === 'xmp' && (at = endedIn(list, 'p')) >= 0) list.popTo(at);
                    // Before most start tags, a browser opens its formatting elements again. The start tag of a
                    // formatting element, of a button and of an option element does that later (opensIn).
                    if (!keepsClosed.test(name) && !formatting.test(name) && !inColumns(list)) reopens(list);
                };
                // Opens an element in the list outside, or in the list of the svg element, with these rules of a browser:
                // - A browser opens no element for some start tags (ignoredInBody), and for the start tag of a
                //   table part outside a table.
                // - In a table, the start tag of a table part ends the elements up to the place of that part
                //   (partIn). A table start tag can end the table (tableStartIn).
                // - A template element that reads only col and template start tags opens no other element
                //   (inColumns).
                // - A start tag can end a p element (closesP), a list item (itemStop) or the element on top
                //   (endsOnTop, endedOnTop). An a, nobr, button or select start tag can end an open element of
                //   its own name.
                // - After a form start tag, a browser opens no second form element (inForm).
                var opensIn = function (list, name, tag) {
                    var names = list.names, at;
                    if (ignoredInBody.test(name) || (name !== 'template' && inColumns(list))) return;
                    if (tableParts.test(name) && name !== 'table') {
                        var part = partIn(list, name);
                        if (!part) return;
                        list.popTo(part.to);
                        for (at = 0; at < part.adds.length; at++) list.push(part.adds[at]);
                        if (!part.opens) return;
                    } else {
                        if (name === 'table') {
                            var table = tableStartIn(list);
                            if (table === ignoresTable) return;
                            if (table >= 0) list.popTo(table);
                        }
                        // After a form start tag, a browser ignores each form start tag up to a form end tag. In a
                        // template element, it ignores none.
                        if (name === 'form' && inForm && !inTemplate()) return;
                        // In a table, outside a cell and a caption, a browser ends a form element at its start tag. So the
                        // tag opens no element there, and ends no p element.
                        if (name === 'form' && tableStartIn(tablesOf()) !== opensTable) {
                            if (!inTemplate()) {
                                inForm = true;
                                formLevel = forms() + 1;
                            }
                            return;
                        }
                        // A select start tag in a select element ends that element, and opens no element.
                        if (name === 'select' && (at = endedIn(list, 'select')) >= 0) return list.popTo(at);
                        if (closesP.test(name) && (at = endedIn(list, 'p')) >= 0) list.popTo(at);
                        // Without an open item, the list needs no search.
                        if (name === 'li' ? list.has('li') : /^d[dt]$/.test(name) && (list.has('dd') || list.has('dt'))) {
                            work += names.length;
                            for (at = names.length - 1; at >= 0; at--) {
                                if (name === 'li' ? names[at] === 'li' : /^(dd|dt)$/.test(names[at])) { list.popTo(at); break; }
                                if (itemStop.test(names[at])) break;
                            }
                            work -= Math.max(at, 0);
                        }
                        // In a select element, an option or optgroup start tag ends each element on top that has an
                        // optional end tag. An option start tag ends no optgroup element.
                        if (/^opt(ion|group)$/.test(name) && endedIn(list, 'select') >= 0) endsOnTopOf(list, name === 'option' ? 'optgroup' : '');
                        // In a ruby element, an rb, rp, rt or rtc start tag ends those elements too. An rp or rt
                        // start tag ends no rtc element.
                        if (/^r(b|p|t|tc)$/.test(name) && inScope(list, 'ruby')) endsOnTopOf(list, /^r[pt]$/.test(name) ? 'rtc' : '');
                        if (hasOwn(endsOnTop, name) && names.length && endsOnTop[name].test(names[names.length - 1])) list.popTo(names.length - 1);
                        if (name === 'button' && (at = endedIn(list, name)) >= 0) list.popTo(at);
                        // An a start tag ends an a element of "active", also one that the tag does not end as an
                        // end tag does. A nobr start tag ends an open nobr element.
                        for (at = active.length - 1; name === 'a' && at >= 0 && active[at] !== null && active[at].name !== 'a'; at--);
                        var link = name === 'a' && at >= 0 ? active[at] : null;
                        if (link) {
                            var linkId = link.id;
                            adopts('a');
                            // A browser then takes that element off its two lists, when the steps left it there. The
                            // steps can leave a copy of the element, which has a new number and stays.
                            var place = link.id === linkId ? placeOf(linkId) : null;
                            if (link.id === linkId && (at = active.indexOf(link)) >= 0) active.splice(at, 1);
                            if (place) place.list.remove(place.at);
                        }
                        if (formatting.test(name) || /^(button|option|optgroup)$/.test(name)) reopens(list);
                        if (name === 'nobr' && inScope(list, 'nobr')) {
                            adopts('nobr');
                            reopens(list);
                        }
                    }
                    list.push(name);
                    if (formatting.test(name)) remembers(name, tag || '', list.id(names.length - 1));
                    // A browser puts a marker into its list of formatting elements at these start tags.
                    if (/^(applet|caption|marquee|object|td|template|th)$/.test(name)) active.push(null);
                    if (name === 'form' && !inTemplate()) {
                        inForm = true;
                        formLevel = forms();
                    }
                };
                // Opens an element of HTML in the list outside, or in the list of the svg element.
                var opensHtml = function (element, tag) {
                    // A table part can start in an element of the svg element that holds HTML. With no table in
                    // the svg element, a table outside reads that start tag, which also ends the svg element.
                    var reads = open.length > 0 && !within.has('table') && !within.has('template');
                    if (reads && partIn(outside, element)) leave();
                    // The same applies to a table start tag: a table outside can read it too.
                    var table = reads && element === 'table' ? tableStartIn(outside) : opensTable;
                    if (table === ignoresTable) return;
                    if (table >= 0) leave();
                    opensIn(open.length ? within : outside, element, tag);
                    if (outside.names.length > maxOpenElements || work > maxOutsideWork) { outside = null; past = true; }
                };
                return {
                    // The namespace of the current element. A browser reads a CDATA section only in an SVG
                    // or MathML element, also in one that holds HTML, such as foreignObject.
                    current: function () { return open.length ? open[open.length - 1].space : 'html'; },
                    // Reads the text of a source between two tags, or the text of a CDATA section. At text in the
                    // content of HTML, a browser opens its formatting elements again. White space does not do that
                    // when the current element is one of tableNode, or a template element that holds table parts.
                    // Text with another character also ends a colgroup element. Chrome drops each NUL character in
                    // the content of HTML, so such a character is no text here.
                    between: function (source, from, to) {
                        var top = open[open.length - 1];
                        if (!outside || to <= from || (top && !holdsHtml(top, ''))) return;
                        var list = top ? within : outside, names = list.names, last = names[names.length - 1], columns = last === 'colgroup';
                        if ((!active.length && !columns) || inColumns(list)) return;
                        var read = source.slice(from, to).replace(/\0/g, '');
                        if (!read) return;
                        var visible = /[^\t\n\f\r ]/.test(read), modes = modesOf(list);
                        if (visible && columns) list.popTo(names.length - 1);
                        var parts = tableNode.test(last) || (last === 'template' && /^(table|rows|row)$/.test(modes[modes.length - 1]));
                        if (visible || !parts) reopens(list);
                        if (work > maxOutsideWork) { outside = null; past = true; }
                    },
                    // True when a template element that reads only col and template start tags ignores the start
                    // tag of that name. A browser then reads the text after a tag such as "<script>" as markup.
                    ignores: function (element) {
                        return !!outside && element !== 'template' && element !== 'col' && inColumns(open.length ? within : outside);
                    },
                    // The number of the open form elements, and the place among them of the element that the form start
                    // tag in effect opened. That place is 0 when no form start tag is in effect.
                    forms: forms,
                    formAt: function () { return inForm ? formLevel : 0; },
                    // The number of the open template elements of HTML.
                    templates: function () { return (outside ? outside.count('template') : 0) + within.count('template'); },
                    // True when the current element is an element of svg or MathML that holds no HTML. A start tag of
                    // HTML, such as span, then ends that element.
                    foreign: function () { return open.length > 0 && !holdsHtml(open[open.length - 1], 'span'); },
                    // The number of the open elements, and the open element at a place of the list.
                    size: function () { return open.length; },
                    // The open elements are those around the caret of an insert. A browser reads the markup of an
                    // insert with the element at the caret, and a tag of that markup ends no element around it.
                    keep: function () { floor = open.length; },
                    at: function (index) { return open[index]; },
                    // True when the list of the elements outside passed one of its two limits. The object then keeps no list.
                    past: function () { return past; },
                    of: function (element, tag) {
                        var top = open[open.length - 1], html = !top || holdsHtml(top, element);
                        if (!html && (breaksOut.test(element) || (element === 'font' && attributeOfStartTag(tag, fontBreaksOut) !== null))) {
                            while (open.length > floor && !holdsHtml(open[open.length - 1], '')) drop();
                            html = true;
                        }
                        if (!html) return top.space;
                        // A caller opens no element for a start tag such as col or input. So the effects of a
                        // start tag on the open elements are here. In a table, a col start tag opens a colgroup
                        // element.
                        if (outside) {
                            var list = open.length ? within : outside;
                            quiet = false;
                            startsIn(list, element);
                            if (element === 'col' && list.names[list.names.length - 1] !== 'colgroup') opensHtml('colgroup');
                            if (outside && (outside.names.length > maxOpenElements || work > maxOutsideWork)) { outside = null; past = true; }
                        }
                        return element === 'svg' || element === 'math' ? element : 'html';
                    },
                    open: function (element, space, tag) {
                        if (outside && space === 'html') return opensHtml(element, tag);
                        if (!open.length && space === 'html') return;
                        // Such a template element also ignores an svg or math start tag.
                        if (outside && inColumns(open.length ? within : outside)) return;
                        var encoding = null;
                        // A browser reads the character references in the value of the encoding attribute. So the inert
                        // element reads the tag, as for keyOf.
                        if (space === 'math' && element === 'annotation-xml') {
                            tagReader.innerHTML = tag;
                            if (tagReader.firstChild && tagReader.firstChild.nodeType === 1) encoding = tagReader.firstChild.getAttribute('encoding');
                            tagReader.innerHTML = '';
                        }
                        enter({
                            name: element, space: space, text: space === 'math' && mathHoldsHtml.test(element),
                            html: space === 'svg' ? svgHoldsHtml.test(element) : encoding !== null && htmlEncoding.test(encoding)
                        });
                    },
                    end: function (name) {
                        var size = open.length, space = size ? open[size - 1].space : 'html';
                        quiet = name === 'template';
                        // In an svg or math element, a browser reads an end tag of p or br as a
                        // start tag of breaksOut (of). Such a tag ends each element up to a part
                        // that holds HTML.
                        if ((name === 'p' || name === 'br') && open.length && !holdsHtml(open[open.length - 1], '')) {
                            while (open.length > floor && !holdsHtml(open[open.length - 1], '')) drop();
                        }
                        // A browser reads a br end tag as a br start tag. That tag opens the formatting elements
                        // again. A template element with no start tag in it ignores that end tag.
                        if (name === 'br') {
                            var content = open.length ? within : outside, modes = outside ? modesOf(content) : [];
                            if (outside && !(content.names[content.names.length - 1] === 'template' && modes[modes.length - 1] === '')) startsIn(content, 'br');
                            if (outside && (outside.names.length > maxOpenElements || work > maxOutsideWork)) { outside = null; past = true; }
                            return;
                        }
                        var i = count[name] ? open.length - 1 : -1, inHtml = false, at;
                        // Without the list outside, an end tag ends the nearest open element with its name.
                        for (; !outside && i >= 0; i--) {
                            if (open[i].space !== 'html' && inHtml) break;
                            if (open[i].name === name) {
                                while (open.length > i) drop();
                                break;
                            }
                            if (open[i].space === 'html') inHtml = true;
                        }
                        // In an element of svg or MathML, an end tag ends the nearest such element with its name.
                        // In a MathML element, Chrome gives an end tag no SVG name with a capital letter. So such
                        // a tag, as "</foreignObject>", ends no element of svg there. In an svg element, Chrome gives
                        // the tag that name, and the tag ends no element of MathML.
                        var capital = svgNameWithCapital.test(name), apart = !capital ? '' : space === 'math' ? 'svg' : space === 'svg' ? 'math' : '';
                        for (; outside && i >= floor && open[i].space !== 'html'; i--) {
                            if (open[i].name !== name || open[i].space === apart) continue;
                            while (open.length > i) drop();
                            return;
                        }
                        // An end tag that ends no element of the svg element can end an element outside. In an svg
                        // element, Chrome gives an end tag its SVG name with a capital letter, such as foreignObject.
                        // With that name, the tag ends no element of HTML.
                        if (!outside || (space === 'svg' && svgNameWithCapital.test(name))) return;
                        // A form end tag lets the next form start tag open an element again. After a form end tag that
                        // ended no element, a browser ignores each form end tag up to the next form start tag.
                        if (name === 'form' && !inTemplate()) {
                            if (!inForm) return;
                            inForm = false;
                            // The tag ends only the element of the form start tag that was in effect. Another tag can end
                            // that element first.
                            if (forms() < formLevel) return;
                        }
                        // A browser ends a formatting element with its list of such elements (adopts). Without an
                        // element of that name in that list, the tag is as each other end tag.
                        var other = formatting.test(name);
                        if (other && adopts(name)) {
                            if (work > maxOutsideWork) { outside = null; past = true; }
                            return;
                        }
                        // An element of HTML in the svg element reads the end tag with the rules of the list outside.
                        if (open.length && (at = endedIn(within, name, other)) >= 0) return endIn(within, name, at);
                        // In a template element with no table, a table end tag ends an open row, row group or caption.
                        if (open.length && name === 'table' && (at = partsEndIn(within)) >= 0) return within.popTo(at);
                        if (open.length && open.length !== size) return;
                        at = endedIn(outside, name, other);
                        if (work > maxOutsideWork) { outside = null; past = true; return; }
                        // Such an end tag does not pass an element that holds HTML, such as foreignObject, or an
                        // annotation-xml element. The end tag of a template element passes each element. So does
                        // the end tag of a table part, up to a table or a template element.
                        var passes = name === 'template' || (tableParts.test(name) && !within.has('table') && !within.has('template'));
                        if (at < 0 && name === 'table' && passes && (at = partsEndIn(outside)) >= 0) {
                            leave();
                            return outside.popTo(at);
                        }
                        if (at < 0 || (!passes && stops > 0)) return;
                        // A browser ends no svg or math element at the end tag of a form element.
                        if (name !== 'form' || outside.has('template')) leave();
                        endIn(outside, name, at);
                    }
                };
            };
            // TinyMCE reads a start tag as an element with no content when the first "/" of its
            // attributes is their last character. A browser ignores that "/" for an HTML element
            // that can have content: <div class="a" />text</div> is one div element with its text.
            // So a save moved that text out of the element that the page showed it in.
            // - A space goes after that "/". TinyMCE then keeps the element open, and reads the
            //   same attributes. The editor of a trusted role has this rule in carryNames (below).
            // - A "/" directly after the name of an element gets a space in its place
            //   (spaceForSlash), where TinyMCE then reads a tag (restOfTag).
            // - An element that can have no content keeps the rule of TinyMCE. So does an SVG or
            //   a MathML element (namespaces), and each tag past maxOpenElements open elements.
            // The spec text-editor-trusted-markup holds the cases.
            var valueWithNoQuotesPattern = /=\s*[^\s"'][^\s]*$/, slashAfterName = /<([A-Za-z][A-Za-z0-9\-_:.]*)\/(?!>)/g;
            var restOfTag = /^[^"'>]+(?:"[^"]*"|'[^']*'|[^>]*)(?:\s+[^"'>]+(?:"[^"]*"|'[^']*'|[^>]*))*>/;
            // The test reads the attributes without their quoted values: an equals sign in a quoted
            // value starts no value.
            var valueWithNoQuotesAtEnd = { test: function (attributes) { return valueWithNoQuotesPattern.test(attributes.replace(/"[^"]*"|'[^']*'/g, '""')); } };
            var spaceForSlash = function (markup, rawText) {
                slashAfterName.lastIndex = 0;
                var found = slashAfterName.exec(markup);
                if (!found) return markup;
                var source = markup + '>', at = 0, slashes = [], token, read = false;
                while (found) {
                    // The next token of TinyMCE at or after the place of the walk. As the parser:
                    // a token that needs the added ">" is text.
                    if (!read || (token && token.index < at)) {
                        markupToken.lastIndex = at;
                        token = markupToken.exec(source);
                        if (token && token.index + token[0].length > markup.length) token = null;
                        read = true;
                    }
                    var name = null;
                    if (found.index < (token ? token.index : markup.length)) {
                        var slash = found.index + found[0].length - 1;
                        // No ">" after that place: no later place is a tag.
                        if (markup.indexOf('>', slash) < 0) break;
                        // As the parser, the pattern reads the markup with a ">" after it. Without
                        // a ">" after the last value, the pattern can take very long. A tag that
                        // needs the added ">" is text.
                        var rest = restOfTag.exec(source.slice(slash + 1));
                        if (rest && slash + 1 + rest[0].length <= markup.length) {
                            slashes.push(slash);
                            name = found[1];
                            at = slash + 1 + rest[0].length;
                        } else {
                            at = found.index + 1;
                        }
                    } else {
                        if (!token) break;
                        name = token[1];
                        at = token.index + token[0].length;
                    }
                    var endTag = name && hasOwn(rawText, name.toLowerCase()) && rawText[name.toLowerCase()];
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = at;
                        var rawEnd = endTag.exec(markup);
                        at = rawEnd ? rawEnd.index + rawEnd[0].length : markup.length;
                    }
                    if (found.index < at) {
                        slashAfterName.lastIndex = at;
                        found = slashAfterName.exec(markup);
                    }
                }
                if (!slashes.length) return markup;
                var out = '', from = 0;
                for (var s = 0; s < slashes.length; s++) {
                    out += markup.slice(from, slashes[s]) + ' ';
                    from = slashes[s] + 1;
                }
                return out + markup.slice(from);
            };
            var maxOpenElements = 512;
            // The most elements that the searches of the list outside an svg element read for one source (namespaces).
            var maxOutsideWork = 1000000;
            // The names of the elements that the parser of TinyMCE keeps open while it reads markup.
            // - A start tag of some elements ends an open element of the same name. An example is
            //   a second p or li start tag with no end tag before it.
            // - An end tag ends the nearest open element of its name, with each element in it. An
            //   end tag with no open element of its name ends none. The count of each name tells
            //   that with no search of the list.
            var openElements = function () {
                var names = [], count = Object.create(null), selfClosing = editor.schema.getSelfClosingElements();
                var list = {
                    names: names,
                    // True when an element of that name is open.
                    has: function (name) { return count[name] > 0; },
                    // The number of the open elements of that name.
                    count: function (name) { return count[name] || 0; },
                    // The index of the nearest open element of that name, or -1.
                    find: function (name) { return count[name] ? names.lastIndexOf(name) : -1; },
                    // Takes the element at that index off the list. The elements after it stay.
                    remove: function (index) { count[names.splice(index, 1)[0]]--; },
                    // Puts an element of that name at that index. The elements from that index stay after it.
                    insert: function (index, name) {
                        names.splice(index, 0, name);
                        count[name] = (count[name] || 0) + 1;
                    },
                    // Ends each element from that index. "ended" gets the name and the index of
                    // each one.
                    popTo: function (index, ended) {
                        for (var p = names.length - 1; p >= index; p--) {
                            count[names[p]]--;
                            if (ended) ended(names[p], p);
                        }
                        names.length = index;
                    },
                    push: function (name, ended) {
                        if (hasOwn(selfClosing, name) && names[names.length - 1] === name) list.popTo(names.length - 1, ended);
                        names.push(name);
                        count[name] = (count[name] || 0) + 1;
                    }
                };
                return list;
            };
            var openTags = function (markup, rawText) {
                if (typeof markup !== 'string') return markup;
                rawText = rawText || editor.schema.getSpecialElements();
                markup = spaceForSlash(markup, rawText);
                if (markup.indexOf('/>') < 0) return markup;
                var source = markup + '>', out = '', index = 0, match, spaces = namespaces(foreignName.test(markup)), read;
                var voidElements = editor.schema.getShortEndedElements();
                var opened = openElements(), openNames = opened.names;
                markupToken.lastIndex = 0;
                while ((match = (read = markupToken.lastIndex, markupToken.exec(source)))) {
                    spaces.between(source, read, match.index);
                    var tag = match[0], end = match.index + tag.length;
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length) break;
                    if (tag.charAt(1) === '/') {
                        var ended = tag.slice(2, -1).toLowerCase(), endedAt = opened.find(ended);
                        spaces.end(ended);
                        if (endedAt >= 0) opened.popTo(endedAt);
                        continue;
                    }
                    // In an svg or math element, a browser reads the characters of a CDATA section as text.
                    if (tag.slice(0, 9) === '<![CDATA[' && spaces.current() !== 'html') spaces.between(source, match.index + 9, end - 3);
                    if (!match[1]) continue;
                    var name = match[1].toLowerCase(), attributes = match[2] || '', ns = spaces.of(name, tag);
                    var endTag = hasOwn(rawText, name) && rawText[name];
                    var closed = attributes.charAt(attributes.length - 1) === '/';
                    if (!hasOwn(voidElements, name) && !endTag) {
                        var empty = closed && emptyMark(attributes);
                        if (ns === 'html' && empty && openNames.length < maxOpenElements) {
                            out += markup.slice(index, end - 2) + (attributes === '/' ? ' >' : '/ >');
                            index = end;
                            empty = false;
                        }
                        if (!empty) opened.push(name);
                        // For a browser, a "/" in a value with no quotes ends no element.
                        if (ns === 'html' || !closed || valueWithNoQuotesAtEnd.test(attributes)) spaces.open(name, ns, tag);
                    }
                    // For a browser, that "/" ends an SVG or a MathML element with a raw text
                    // name, such as <title/>. TinyMCE reads raw text to the end tag of that name,
                    // or to the end of the markup. So such a tag gets an end tag after it.
                    if (endTag && ns !== 'html' && closed && !valueWithNoQuotesAtEnd.test(attributes)) {
                        out += markup.slice(index, end - 2) + ' ></' + match[1] + '>';
                        index = end;
                        endTag = null;
                    }
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var rawEnd = endTag.exec(markup);
                        markupToken.lastIndex = rawEnd ? rawEnd.index + rawEnd[0].length : markup.length;
                    }
                }
                return index ? out + markup.slice(index) : markup;
            };
            // The markup with one more line feed directly after each start tag of a pre or textarea
            // element that a line feed follows. A browser that reads this markup then keeps the
            // line feeds of the given markup: it ignores one line feed after such a start tag.
            // - The tags are those that the parser of TinyMCE reads (markupToken). The text of a
            //   raw text element stays, and a textarea element is such an element.
            // - A browser keeps that line feed in an SVG or a MathML element with one of those
            //   names. So such an element gets no line feed (namespaces). An editor can have no rule
            //   for svg or math. It then removes that element, and a browser reads an HTML element.
            // - With preMark, such a start tag gets that attribute, and no line feed. The caller then puts
            //   the line feed into the document that reads the markup (writtenByBrowser).
            // - That attribute goes directly after the name of the element. After an attribute with "=" and
            //   no value, such as class=, a browser would read it as the value of that attribute. When a
            //   browser does not end the name there, the attribute goes to the end of the start tag.
            var keepsFirstLine = /^(pre|textarea)$/, lineFeedAfterTag = /^(?:\r\n?|\n)/;
            var lineFeedForBrowser = function (markup, preMark) {
                if (!/<(?:pre|textarea)/i.test(markup)) return markup;
                var rawText = editor.schema.getSpecialElements(), voidElements = editor.schema.getShortEndedElements();
                var source = markup + '>', out = '', index = 0, match, spaces = namespaces(foreignName.test(markup)), read;
                markupToken.lastIndex = 0;
                while ((match = (read = markupToken.lastIndex, markupToken.exec(source)))) {
                    spaces.between(source, read, match.index);
                    var tag = match[0], end = match.index + tag.length;
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length) break;
                    if (tag.charAt(1) === '/') { spaces.end(tag.slice(2, -1).toLowerCase()); continue; }
                    if (tag.slice(0, 9) === '<![CDATA[' && spaces.current() !== 'html') spaces.between(source, match.index + 9, end - 3);
                    if (!match[1]) continue;
                    var name = match[1].toLowerCase(), attributes = match[2] || '', ns = spaces.of(name, tag);
                    var endTag = hasOwn(rawText, name) && rawText[name];
                    var closed = attributes.charAt(attributes.length - 1) === '/';
                    if ((ns === 'html' || !editor.schema.getElementRule(ns)) && keepsFirstLine.test(name) && lineFeedAfterTag.test(markup.substr(end, 2))) {
                        var nameEnd = match.index + 1 + name.length;
                        var markAt = /[\t\n\f\r \/>]/.test(markup.charAt(nameEnd)) ? nameEnd : end - 1;
                        if (preMark) out += markup.slice(index, markAt) + preMark + markup.slice(markAt, end);
                        else out += markup.slice(index, end) + '\n';
                        index = end;
                    }
                    if (!hasOwn(voidElements, name) && !endTag && (ns === 'html' || !closed || valueWithNoQuotesAtEnd.test(attributes))) {
                        spaces.open(name, ns, tag);
                    }
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var rawEnd = endTag.exec(markup);
                        markupToken.lastIndex = rawEnd ? rawEnd.index + rawEnd[0].length : markup.length;
                    }
                }
                return index ? out + markup.slice(index) : markup;
            };
            // The markup with a mark in each pre start tag that another tag follows directly. TinyMCE
            // removes some elements with no content, such as a b element. A line feed after such an
            // element is then the first text of the pre element. A browser ignores a line feed only
            // directly after the start tag, so that line feed is content (the parser filter above).
            // - The tags are those that the parser of TinyMCE reads (markupToken).
            var firstName = 'data-cama-first-' + paragraph_mark, firstMark = ' ' + firstName + '="1"';
            var tagAfterPre = function (markup) {
                if (typeof markup !== 'string' || !/<pre/i.test(markup)) return markup;
                var rawText = editor.schema.getSpecialElements(), source = markup + '>', out = '', index = 0, match;
                markupToken.lastIndex = 0;
                while ((match = markupToken.exec(source))) {
                    var end = match.index + match[0].length;
                    if (end > markup.length) break;
                    if (!match[1]) continue;
                    var name = match[1].toLowerCase(), endTag = hasOwn(rawText, name) && rawText[name];
                    if (name === 'pre' && markup.charAt(end) === '<') {
                        var nameEnd = match.index + 1 + match[1].length;
                        out += markup.slice(index, nameEnd) + firstMark;
                        index = nameEnd;
                    }
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var rawEnd = endTag.exec(markup);
                        markupToken.lastIndex = rawEnd ? rawEnd.index + rawEnd[0].length : markup.length;
                    }
                }
                return index ? out + markup.slice(index) : markup;
            };
            // TinyMCE removes the last br element of a block when it reads markup and at each save.
            // It does not read the attributes of that element. So <br style="clear: both"> at the
            // end of a block went at a save. The editor of a trusted role keeps such a br element
            // (below). The editor of each other role keeps it with the code here.
            // - breaksWithNotes puts a comment with the mark of the editor after a br tag with an
            //   attribute. It does so when an end tag, a block or the end of the markup follows
            //   that tag. The br element is then not the last node of its block. The parse function
            //   of the editor removes the comments from the tree (dropBreakNotes).
            // - The serialize function gets a copy of the content, in a document with no window.
            //   Such a copy loads no image and runs no handler of the content. There, a wbr
            //   element with the mark follows such a br element and the br elements directly
            //   after it. The wbr elements go from the result.
            // - An attribute with a data-mce- name is no attribute of the content.
            // - The parser of TinyMCE reads a comment start with no end as text. A comment of the editor
            //   after that start gives it an end, and the content then holds that comment. So no comment of
            //   the editor goes after such a start.
            var breakNote = 'cama-br-' + paragraph_mark, breakWithAttribute = /<br\s+[^\s\/>]/i;
            var contentAttribute = function (attributes) {
                var pair;
                attributeOfTag.lastIndex = 0;
                while ((pair = attributeOfTag.exec(attributes))) if (!/^data-mce-/i.test(pair[1])) return true;
                return false;
            };
            var breaksWithNotes = function (markup) {
                if (typeof markup !== 'string' || !breakWithAttribute.test(markup)) return markup;
                var blocks = editor.schema.getBlockElements(), rawText = editor.schema.getSpecialElements();
                var source = markup + '>', out = '', index = 0, textFrom = 0, match;
                markupToken.lastIndex = 0;
                while ((match = markupToken.exec(source))) {
                    var end = match.index + match[0].length, name = match[1] && match[1].toLowerCase();
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length || markup.slice(textFrom, match.index).indexOf('<!--') >= 0) break;
                    textFrom = end;
                    if (!name) continue;
                    if (name === 'br' && match[2] && contentAttribute(match[2])) {
                        var next = end;
                        while (next < markup.length && /[\t\n\f\r ]/.test(markup.charAt(next))) next++;
                        var follows = /^<([A-Za-z][A-Za-z0-9]*)/.exec(markup.substr(next, 32));
                        if (next >= markup.length || markup.substr(next, 2) === '</' || (follows && hasOwn(blocks, follows[1].toLowerCase()))) {
                            out += markup.slice(index, end) + '<!--' + breakNote + '-->';
                            index = end;
                        }
                    }
                    var endTag = hasOwn(rawText, name) && rawText[name];
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var rawEnd = endTag.exec(markup);
                        textFrom = markupToken.lastIndex = rawEnd ? rawEnd.index + rawEnd[0].length : markup.length;
                    }
                }
                return index ? out + markup.slice(index) : markup;
            };
            var dropBreakNotes = function (root) {
                var notes = [], n;
                for (var node = root; node; node = node.walk()) if (node.type === 8 && node.value === breakNote) notes.push(node);
                for (n = 0; n < notes.length; n++) notes[n].remove();
            };
            // A span element of this type is a selection mark of TinyMCE.
            var selectionMark = function (node) { return node.nodeName === 'SPAN' && node.getAttribute('data-mce-type') === 'bookmark'; };
            // Puts a wbr element with the mark of the editor after a br element of a copy for the
            // serializer. The mark goes after the br elements that follow directly. As for TinyMCE,
            // a selection mark between two br elements does not count.
            var markAfterBreak = function (br) {
                var last = br, next = br.nextSibling, mark = br.ownerDocument.createElement('wbr');
                for (; next && (next.nodeName === 'BR' || selectionMark(next)); next = next.nextSibling) {
                    if (next.nodeName === 'BR') last = next;
                }
                mark.setAttribute('data-cama-br', paragraph_mark);
                Node.prototype.insertBefore.call(last.parentNode, mark, last.nextSibling);
            };
            // Takes those wbr elements from the result of the serializer, a String or a tree.
            var breakMarks = new RegExp('<wbr data-cama-br="' + paragraph_mark + '" ?/?>', 'g');
            var dropBreakMarks = function (result) {
                if (typeof result === 'string') return result.replace(breakMarks, '');
                var marks = [];
                for (var node = result; node; node = node.walk()) {
                    if (node.name === 'wbr' && node.attr('data-cama-br') === paragraph_mark) marks.push(node);
                }
                for (var m = 0; m < marks.length; m++) marks[m].remove();
                return result;
            };
            // True for an element before which the parser of TinyMCE removes white space.
            var tinymceBlock = function (name) {
                return Object.prototype.hasOwnProperty.call(editor.schema.getBlockElements(), name) ||
                    /^(script|style|head|html|body|title|meta|param)$/.test(name);
            };
            // Six elements that show nothing, which the parser of TinyMCE reads as blocks.
            var showsNoContent = /^(script|style|title|meta|param|noscript)$/i;
            // True when the white space at that side of an element that shows nothing is
            // content (showsNoContent). Such elements can stand side by side. The caller keeps the
            // "known" object for its calls in the sequence of the elements. It holds the last element
            // with an answer, and that answer serves the next element too. Without it, the time for a
            // long run of such elements grew with the square of their number.
            var spaceBeside = function (element, after, root, known) {
                if (!showsNoContent.test(String(element.nodeName))) return false;
                var read = function (node) { return after ? node.nextSibling : previousOf(node); };
                var beside = read(element), found = false, other;
                while (beside && beside.nodeType === 3 && beside.nodeValue === '') beside = read(beside);
                if (!beside || beside.nodeType !== 3 || !(after ? /^[ \t\r\n]/ : /[ \t\r\n]$/).test(beside.nodeValue)) return false;
                // The test reads through a comment and through another element that
                // shows nothing.
                for (other = beside; other && !found; other = read(other)) {
                    if (other === known.element) { found = known.answer; break; }
                    if (other.nodeType === 3) found = /[^ \t\r\n]/.test(other.nodeValue);
                    else if (other.nodeType !== 8 && !(other.nodeType === 1 && showsNoContent.test(String(other.nodeName)))) break;
                }
                if (!found && other !== known.element) {
                    if (!other) other = parentOf(element) === root ? null : parentOf(element);
                    found = !!other && other.nodeType === 1 && other.nodeName !== 'BR' && !tinymceBlock(String(other.nodeName).toLowerCase());
                }
                known.element = element;
                known.answer = found;
                return found;
            };
            // The parser of TinyMCE removes the white space beside an element that shows nothing
            // (showsNoContent). The editor of a role that is not trusted also removes most of these
            // elements. So "a <script>x()</script> b" became "ab".
            // - For that editor, a text with the mark of the editor takes the place of that white
            //   space in the markup (gapMark). The unmarkGroups function makes one space of it again.
            // - The text takes the place only between two parts of one line that show something.
            // - The editor of a trusted role has this rule in carryNames (spaceMark, below).
            var gapMark = '_cama-gap-' + paragraph_mark + '_', hiddenTag = /<(?:script|style|title|meta|param|noscript)/i;
            var gapRun = new RegExp('(?:' + gapMark + ')+', 'g');
            // True when a text, or an element with no content such as img, stands beside that end of the
            // selection, on the same line. For a role that is not trusted, a processing instruction such as
            // <?php ?> counts too. "back" is true for the side before the selection.
            var showsBeside = function (node, offset, back) {
                var root = editor.getBody(), beside = back ? previousOf : nextOf, text = /[^ \t\r\n\ufeff]/, parent = node, next;
                if (nodeTypeOf(node) === 3) {
                    if (text.test(back ? node.nodeValue.slice(0, offset) : node.nodeValue.slice(offset))) return true;
                    parent = parentOf(node);
                    next = beside(node);
                } else next = childrenOf(node)[back ? offset - 1 : offset];
                while (true) {
                    if (!next) {
                        if (!parent || parent === root || tinymceBlock(nodeNameOf(parent).toLowerCase())) return false;
                        next = beside(parent);
                        parent = parentOf(parent);
                        continue;
                    }
                    var type = nodeTypeOf(next), name = type === 1 ? nodeNameOf(next).toLowerCase() : '';
                    if (type === 3 && text.test(next.nodeValue)) return true;
                    // A processing instruction, which is a comment in an HTML document (gapParts).
                    if (!trusted && (type === 7 || (type === 8 && next.nodeValue.charAt(0) === '?'))) return true;
                    if (name && !showsNoContent.test(name)) {
                        if (name === 'br' || tinymceBlock(name)) return false;
                        var children = childrenOf(next);
                        if (!children.length) return true;
                        parent = next;
                        next = children[back ? children.length - 1 : 0];
                        continue;
                    }
                    next = beside(next);
                }
            };
            // "keeps" is true for a caret in an element such as code, whose white space the parser keeps.
            // "spaced" is true for a caret directly after white space in a text, and "inline" for a caret in an
            // inline element. "context" holds the start tags of the elements of svg or MathML around the caret, from
            // the outer one. It is null for a caret in an element of HTML.
            var sidesOfCaret = function () {
                var rng = editor.selection.getRng(), whiteSpace = editor.schema.getWhiteSpaceElements();
                var keeps = editor.dom.getParent(rng.startContainer, function (node) { return hasOwn(whiteSpace, String(nodeNameOf(node))); });
                var start = rng.startContainer, inText = nodeTypeOf(start) === 3, holder = inText ? parentOf(start) : start;
                var spaced = inText && /[ \t\r\n]/.test(start.nodeValue.charAt(rng.startOffset - 1)), inline = holder !== editor.getBody() && !editor.dom.isBlock(holder);
                var context = null;
                for (var up = holder; up && nodeTypeOf(up) === 1 && spaceOfElement(up) !== htmlSpace; up = parentOf(up)) {
                    var encoding = localNameOf(up) === 'annotation-xml' && attributeOf(up, 'encoding');
                    (context = context || []).unshift('<' + localNameOf(up) + (encoding ? ' encoding="' + editor.dom.encode(encoding) + '"' : '') + '>');
                }
                return { before: showsBeside(start, rng.startOffset, true), after: showsBeside(rng.endContainer, rng.endOffset), keeps: !!keeps, spaced: spaced, inline: inline, context: context };
            };
            // The test of that white space. It reads the markup that the editor gets (markGaps), and a
            // copy of the document for the serializer (markGapsOfTree). The two give it each text, each
            // start tag and each end tag, in the sequence of the content.
            // - A br element and a tag of a block end a line.
            // - A text and an element such as img show something. So does an inline element with no
            //   content that TinyMCE keeps, such as <i class="icon"></i>.
            // - Each other part shows nothing, and the test reads through it. Examples are white space, a
            //   script element and the tags of a b element.
            // - A processing instruction shows something too, because the page can write a text there.
            // A gap is what stands between two parts of one line that show something. The white space of a
            // gap with an element that shows nothing becomes one space.
            // - That space stays in the text with the fewest elements around it. A browser draws no space at
            //   the start and at the end of a button element. So a text in such an element comes last.
            // - Each other white space of the gap goes. Else the first save stored two spaces, and the second
            //   save one. Beside such an element at the start or at the end of a line, all white space goes.
            // - The editor keeps a noscript element. So such an element ends a gap and starts the next one.
            // The markup of an insert or a paste goes into the element at the caret, so it has no top
            // level. For such markup, "sides" says if something shows before and after the caret there
            // (sidesOfCaret). For other markup, it has no value.
            var gapParts = function (sides) {
                var parts = [], opened = openElements(), shownBefore = [], shown = 0, inPre = sides && sides.keeps ? 1 : 0;
                var rawText = editor.schema.getSpecialElements(), voidElements = editor.schema.getShortEndedElements();
                var whiteSpace = editor.schema.getWhiteSpaceElements();
                var add = function (part) {
                    if (part.shows) shown++;
                    parts.push(part);
                };
                // TinyMCE removes the tags of an element with no rule, such as svg. It also removes an
                // element of some kinds when it has no content, such as b.
                var stays = function (name) {
                    var rule = editor.schema.getElementRule(name);
                    return !!rule && !rule.removeEmpty;
                };
                var ended = function (name) { if (hasOwn(whiteSpace, name)) inPre--; };
                // Writes the new white space of a gap into the parts: "head" at the start of a text, and
                // "tail" at its end. "first" and "last" are the parts at the two sides of the gap, and
                // "between" holds the texts in it. "inLine" is false at the start and at the end of a line.
                var oneSpace = function (first, last, between, inLine) {
                    var places = [], best = null, p, part;
                    if (first && first.text && first.stop < first.text.length) places.push([first, 'tail', first.text.slice(first.stop)]);
                    if (last && last.text && last.start > 0) places.push([last, 'head', last.text.slice(0, last.start)]);
                    for (p = 0; p < between.length; p++) {
                        // White space alone beside a noscript element, which stays, became a paragraph of its
                        // own at the top level.
                        if (between[p].atTop && ((first && first.noscript) || (last && last.noscript))) continue;
                        places.push([between[p], 'head', between[p].text]);
                    }
                    for (p = 0; p < places.length; p++) {
                        part = places[p][0];
                        // In a pre or code element, each white-space character stays.
                        if (part.keeps) { if (inLine) part[places[p][1]] = markGroup(places[p][2]); continue; }
                        part[places[p][1]] = '';
                        if (inLine && (!best || part.depth < best[0].depth)) best = places[p];
                    }
                    if (best) best[0][best[1]] = gapMark;
                };
                return {
                    // - "start" is the end of the white space at the start of the text.
                    // - "stop" is the start of the white space at the end of the text.
                    // - "place" is for the caller.
                    text: function (text, start, stop, place) {
                        if (!text) return;
                        var depth = opened.names.length + (opened.find('button') < 0 ? 0 : 1e6);
                        add({ text: text, start: start, stop: stop, place: place, shows: start < stop, keeps: inPre > 0, atTop: !sides && !depth, depth: depth });
                    },
                    instruction: function () { add({ shows: true }); },
                    startTag: function (name) {
                        var hidden = showsNoContent.test(name), ends = !hidden && (name === 'br' || tinymceBlock(name));
                        var holds = !hasOwn(rawText, name) && !hasOwn(voidElements, name);
                        add({ hidden: hidden, noscript: name === 'noscript', ends: ends, shows: !hidden && !ends && !holds && stays(name) });
                        if (!holds) return;
                        opened.push(name, ended);
                        shownBefore[opened.names.length - 1] = shown;
                        if (hasOwn(whiteSpace, name)) inPre++;
                    },
                    endTag: function (name) {
                        var at = opened.find(name), ends = tinymceBlock(name);
                        if (at < 0) return;
                        var empty = shown === shownBefore[at];
                        opened.popTo(at, ended);
                        add({ ends: ends, shows: !ends && empty && stays(name) });
                    },
                    // Calls the function for each text that changes, with the new text.
                    each: function (write) {
                        // True when something shows before, or after, this place on the line.
                        var before = !!sides && sides.before, after = !!sides && sides.after;
                        var first = null, between = [], hidden = false, i, part, stop;
                        for (i = parts.length - 1; i >= 0; i--) {
                            parts[i].after = after;
                            after = parts[i].shows || (!parts[i].ends && after);
                        }
                        for (i = 0; i <= parts.length; i++) {
                            part = parts[i] || { shows: !!sides && sides.after, ends: true };
                            if (!part.shows && !part.ends && !part.noscript) {
                                hidden = hidden || part.hidden;
                                if (part.text) between.push(part);
                                continue;
                            }
                            hidden = hidden || part.noscript || (first && first.noscript);
                            if (hidden) oneSpace(first, part, between, before && (part.shows || (!!part.noscript && part.after)));
                            before = part.shows || (!!part.noscript && before);
                            first = part;
                            between = [];
                            hidden = false;
                        }
                        for (i = 0; i < parts.length; i++) {
                            part = parts[i];
                            if (part.head === undefined && part.tail === undefined) continue;
                            stop = Math.max(part.start, part.stop);
                            write(part, (part.head === undefined ? part.text.slice(0, part.start) : part.head) + part.text.slice(part.start, stop) +
                                (part.tail === undefined ? part.text.slice(stop) : part.tail));
                        }
                    }
                };
            };
            // The test for the dialog box ignores white space. For a true value of "forTest", a paste in an
            // element such as code thus gets the texts of a paste in another element.
            var markGaps = function (markup, inContext, forTest) {
                if (trusted || typeof markup !== 'string' || !hiddenTag.test(markup)) return markup;
                var sides = inContext && sidesOfCaret();
                if (forTest) sides.keeps = false;
                var rawText = editor.schema.getSpecialElements(), source = markup + '>', match, from = 0, parts = gapParts(sides);
                var textTo = function (to) {
                    var text = markup.slice(from, to), start = 0, stop = text.length, run;
                    // A character reference can give white space too, such as "&#32;".
                    markupWhiteSpace.lastIndex = 0;
                    while ((run = markupWhiteSpace.exec(text))) {
                        if (run.index === 0) start = run[0].length;
                        if (run.index + run[0].length === text.length) stop = run.index;
                    }
                    parts.text(text, start, stop, from);
                };
                markupToken.lastIndex = 0;
                while ((match = markupToken.exec(source))) {
                    var tag = match[0], end = match.index + tag.length, name = match[1] ? match[1].toLowerCase() : '';
                    // As the parser: a token that needs the added ">" is text.
                    if (end > markup.length) break;
                    textTo(match.index);
                    if (name) parts.startTag(name);
                    if (tag.charAt(1) === '?') {
                        parts.instruction();
                        // TinyMCE writes a line feed after each processing instruction. Before a noscript
                        // element, it is no white space of a gap. Else the second save stored one more space.
                        if (/^\r?\n<noscript[\s>]/i.test(markup.substr(end, 12))) end = markupToken.lastIndex = markup.indexOf('<', end);
                    }
                    if (tag.charAt(1) === '/') parts.endTag(tag.slice(2, -1).toLowerCase());
                    else if (name && match[2] && emptyMark(match[2])) parts.endTag(name);
                    var endTag = name && hasOwn(rawText, name) && rawText[name];
                    if (isEndPattern(endTag)) {
                        endTag.lastIndex = end;
                        var closed = endTag.exec(markup);
                        end = markupToken.lastIndex = closed ? closed.index + closed[0].length : markup.length;
                    }
                    from = end;
                }
                textTo(markup.length);
                var out = '', index = 0;
                parts.each(function (part, text) {
                    out += markup.slice(index, part.place) + text;
                    index = part.place + part.text.length;
                });
                return index ? out + markup.slice(index) : markup;
            };
            // The same texts in a copy of the document for the serializer. That document can hold two
            // texts side by side, and a text with no character. The normalize method joins them first.
            var markGapsOfTree = function (root) {
                var rawText = editor.schema.getSpecialElements(), parts = gapParts(), node, name, value, first;
                Node.prototype.normalize.call(root);
                node = childrenOf(root)[0];
                while (node) {
                    name = String(nodeNameOf(node)).toLowerCase();
                    first = null;
                    if (nodeTypeOf(node) === 3) {
                        value = node.nodeValue;
                        parts.text(value, (whiteSpaceAtStart.exec(value) || [''])[0].length, endOfText(value), node);
                    } else if (nodeTypeOf(node) === 7 || (nodeTypeOf(node) === 8 && node.nodeValue.charAt(0) === '?')) {
                        // In an HTML document, a processing instruction is a comment that starts with "?".
                        parts.instruction();
                    } else if (nodeTypeOf(node) === 1) {
                        parts.startTag(name);
                        first = !hasOwn(rawText, name) && childrenOf(node)[0];
                        if (!first) parts.endTag(name);
                    }
                    if (first) { node = first; continue; }
                    while (node && !nextOf(node)) {
                        node = parentOf(node);
                        if (node === root) node = null; else parts.endTag(String(nodeNameOf(node)).toLowerCase());
                    }
                    node = node && nextOf(node);
                }
                parts.each(function (part, text) { part.place.nodeValue = text; });
            };
            // The names of the white-space elements of the schema, as a selector.
            var whiteSpaceSelector = function () {
                var names = [], map = editor.schema.getWhiteSpaceElements();
                for (var name in map) if (hasOwn(map, name) && /^[a-z][a-z0-9-]*$/.test(name)) names.push(name);
                return names.join(',');
            };
            // The HTML parser of a browser ends a p element before each of these elements. The
            // schema of TinyMCE does not know listing, plaintext, search and xmp.
            var closesParagraph = /^(address|article|aside|blockquote|center|details|dialog|dir|div|dl|dd|dt|fieldset|figcaption|figure|footer|form|h[1-6]|header|hgroup|hr|li|listing|main|menu|nav|ol|p|plaintext|pre|search|section|summary|table|ul|xmp)$/;
            // A browser does not move a block out of these elements, also in a p element.
            var keepsBlock = /^(button|select|object|marquee|applet|template)$/;
            // True for an element that ends a p element around it. This is a block, or an element that holds
            // a block which a browser does not keep in that p element.
            var endsParagraph = function (element) {
                if (/^(svg|math)$/.test(element.name)) return losesBlock(element, element.name);
                return closesParagraph.test(element.name) || holdsBlock(element);
            };
            // TinyMCE reads the content of a video or an audio element as text. The media plugin shows such an
            // element as a placeholder, and keeps that text in an attribute. For the editor of a trusted role,
            // such an element holds a block when a browser ends a p element around it in that text.
            // - An inert document reads the text in a p element and a media element, and then the letter x.
            //   When the text ends the p element, the x is outside that p element.
            // - A browser reads no block in a comment, in the text of a script or in an attribute value.
            // - A page with scripts reads the content of a noscript element as text, and the inert document
            //   reads it as markup. So that document gets an empty noembed element in the place of that
            //   element. The editor of a trusted role gives mediaForBrowser a body (withoutNoscript, below).
            // - The inert document takes seconds for content that keeps very many elements open. For such
            //   content, mediaForBrowser returns null, and the element holds no block (opensTooMany, below).
            // - With no media plugin, TinyMCE reads that content as nodes. The value of a comment or of a text
            //   node there is no markup, and holdsBlock finds a block among the nodes. So only the text of a raw
            //   text element counts.
            var mediaForBrowser = function (markup) { return markup; };
            // Markup can go in at a caret in an svg or math element. The step for it sets each noscript element
            // aside for its own read in the inert document (htmlAfterForeign). The editor of a trusted role gives
            // these three functions a body (withoutNoscript, below).
            var noscriptAside = function (markup) { return markup; }, noscriptTexts = function () {}, noscriptBack = function (markup) { return markup; };
            var mediaReader = null;
            var mediaHoldsBlock = function (node) {
                var name = node.attr('data-mce-object') || node.name, first = node.firstChild;
                if (!trusted || !/^(video|audio)$/.test(name)) return false;
                var text = first ? first.type === 3 && first.raw && first.value : unescape(node.attr('data-mce-html') || '');
                if (typeof text !== 'string' || text.indexOf('<') < 0) return false;
                var read = mediaForBrowser(text);
                if (read === null) return false;
                mediaReader = mediaReader || document.implementation.createHTMLDocument('');
                mediaReader.body.innerHTML = '<p><' + name + '>' + read + '</' + name + '>x';
                return childrenOf(mediaReader.body).length > 1;
            };
            var holdsBlock = function (node) {
                if (mediaHoldsBlock(node)) return true;
                for (var child = node.firstChild; child; child = child.next) {
                    if (child.type === 1 && !keepsBlock.test(child.name) && endsParagraph(child)) return true;
                }
                return false;
            };
            // An svg or math element keeps a block only in a part that holds HTML, such as
            // foreignObject. A browser moves each other block out of that element, and
            // then ends the p element around it. True for an element with such a block.
            var losesBlock = function (node, space) {
                if (space === 'svg' ? svgHoldsHtml.test(node.name) : mathHoldsHtml.test(node.name)) return false;
                if (node.name === 'annotation-xml' && htmlEncoding.test(node.attr('encoding') || '')) return false;
                for (var child = node.firstChild; child; child = child.next) {
                    if (child.type !== 1) continue;
                    if (breaksOut.test(child.name) ? closesParagraph.test(child.name) || holdsBlock(child) : losesBlock(child, space)) return true;
                }
                return false;
            };
            // A browser ends a p element before a block. With a child rule of a plugin, such as
            // +p[article], the parser of TinyMCE keeps a block in a p element. The document then got an
            // empty p element before and after the block.
            // - So a p element that holds a block becomes a div element. A p element with no attribute
            //   goes from content, when each of its children is a block or holds one. In a paste it
            //   stays as a div element, so that its block does not join the paragraph at the caret.
            // - The editor of a trusted role has this rule with a mark (blockParagraphs, below). A
            //   paste that goes through the document of the paste plugin gets it here, for each
            //   role (forPasteDocument, below).
            // - TinyMCE puts an li element with no list around it into a new ul element, after it split
            //   each p element at its blocks. So the p element still holds that list, and no child rule
            //   permits it there. The editor of another role then splits the p element at the list, as
            //   TinyMCE does for each other list (splitAtLists).
            // - An inline element can stand between the two, such as a link around the li element. That p
            //   element stays, and the browser copies the link into the list item. Without the p element,
            //   a save removed the link.
            // - TinyMCE has no child rule for an svg or a math element, and a browser moves some blocks
            //   out of it. So such an element counts as a block that the p element permits.
            var permitsItsBlock = function (node) {
                for (var child = node.firstChild; child; child = child.next) {
                    if (child.type !== 1 || keepsBlock.test(child.name)) continue;
                    if (/^(svg|math)$/.test(child.name)) {
                        if (losesBlock(child, child.name)) return true;
                    } else if (editor.schema.isValidChild(node.name, child.name) && (closesParagraph.test(child.name) || permitsItsBlock(child))) {
                        return true;
                    }
                }
                return false;
            };
            // - The last p element with content keeps the id attribute, and the clone method copies none.
            // - A part with only white space goes. When each part goes, the p element keeps its attributes
            //   and stands before the first list, as a browser reads such markup.
            var splitAtLists = function (paragraph) {
                var run = [], shows = false, last = null, first = null, next;
                for (var child = paragraph.firstChild; child; child = next) {
                    next = child.next;
                    if (child.type !== 1 || !closesParagraph.test(child.name)) {
                        run.push(child);
                        shows = shows || child.type !== 3 || /[^ \t\r\n]/.test(child.value);
                        continue;
                    }
                    var part = paragraph.clone();
                    while (run.length) part.append(run.shift());
                    if (shows) last = paragraph.parent.insert(part, paragraph, true);
                    paragraph.parent.insert(child, paragraph, true);
                    first = first || child;
                    shows = false;
                }
                var written = [].some.call(paragraph.attributes, ofAuthor);
                // TinyMCE puts a br element after a list whose items have no text.
                if (first && holdsNothing(paragraph)) {
                    if (last && paragraph.attr('id') !== undefined) last.attr('id', paragraph.attr('id'));
                    if (last || !written) paragraph.remove();
                    else paragraph.parent.insert(paragraph.empty(), first, true);
                }
                return !!first;
            };
            var blocksOutOf = function (paragraph, ofPaste) {
                if (!holdsBlock(paragraph)) return false;
                if (!trusted && !permitsItsBlock(paragraph)) return splitAtLists(paragraph);
                var only = !ofPaste && ![].some.call(paragraph.attributes, function (attribute) { return attribute.name !== tokenName; });
                for (var child = paragraph.firstChild; child && only; child = child.next) {
                    if (child.type === 8 || (child.type === 3 && !/[^ \t\r\n]/.test(child.value))) continue;
                    only = child.type === 1 && (closesParagraph.test(child.name) || holdsBlock(child));
                }
                if (only) paragraph.unwrap(); else paragraph.name = 'div';
                if (ofPaste && trusted) paragraph.attr('data-cama-block', withMark(paragraph.attr('data-cama-block')));
                return true;
            };
            // The tree that the paste plugin makes of a paste. The editor of a trusted role reads it
            // with its own child rules (below).
            var parseOfPaste = function (markup) {
                return new tinymce.html.DomParser({}, editor.schema).parse(markup, { forced_root_block: false, isRootContent: true });
            };
            var pasteWithBlocks = function (markup) {
                if (!/<p[\s>]/i.test(markup)) return markup;
                try {
                    var tree = parseOfPaste(markup), paragraphs = [], changed = false;
                    for (var node = tree.firstChild; node; node = node.walk()) if (node.name === 'p') paragraphs.push(node);
                    for (var p = 0; p < paragraphs.length; p++) changed = blocksOutOf(paragraphs[p], true) || changed;
                    return changed ? new tinymce.html.Serializer({ validate: editor.settings.validate }, editor.schema).serialize(tree) : markup;
                } catch (error) {
                    // The parser of TinyMCE stops with an error for some markup. The paste plugin then
                    // gets that markup, as before.
                    return markup;
                }
            };
            // Gives the node to the function, which returns the node or a copy of it for the
            // serializer. The serializer also takes a DocumentFragment, and the functions below read an
            // element. So they get a div element with a copy of the nodes of a fragment.
            var copyForSerializer = function (node, change) {
                if (!node || node.nodeType !== 11) return change(node);
                var inert = document.implementation.createHTMLDocument(''), box = inert.createElement('div');
                box.appendChild(inert.importNode(node, true));
                box = change(box);
                var fragment = box.ownerDocument.createDocumentFragment();
                while (box.firstChild) fragment.appendChild(box.firstChild);
                return fragment;
            };
            if (!trusted) {
                editor.on('PreInit', function () {
                    editor.parser.addNodeFilter('p', function (nodes) {
                        for (var i = 0; i < nodes.length; i++) if (nodes[i].parent) blocksOutOf(nodes[i]);
                    });
                    var serialize = editor.serializer.serialize;
                    // True for a br element with an attribute that the editor writes at a save. TinyMCE
                    // keeps a tabindex attribute under the name data-mce-tabindex. It writes no other
                    // data-mce- name, and no class that holds only its own mce-item- names.
                    var ofContent = function (br) {
                        for (var a = 0; a < br.attributes.length; a++) {
                            var name = br.attributes[a].name, value = br.attributes[a].value;
                            if (name === 'data-mce-tabindex') return true;
                            if (name.indexOf('data-mce-') === 0 || name === tokenName) continue;
                            if (name !== 'class' || !value || value.replace(/(?:^|\s)mce-item-\w+(?!\S)/g, '').length > 0) return true;
                        }
                        return false;
                    };
                    // Writes the texts of markInPre (above) in each pre element that holds a
                    // white-space element.
                    var markPreTexts = function (root, selector) {
                        var elements = [].slice.call(Element.prototype.querySelectorAll.call(root, 'pre'));
                        if (root.nodeName === 'PRE') elements.unshift(root);
                        for (var p = 0; p < elements.length; p++) {
                            if (!Element.prototype.querySelector.call(elements[p], selector)) continue;
                            var walker = root.ownerDocument.createTreeWalker(elements[p], NodeFilter.SHOW_TEXT), text;
                            while ((text = walker.nextNode())) {
                                if (text.nodeValue.indexOf(insertMark) >= 0 || !/[ \t\r\n]/.test(text.nodeValue)) continue;
                                text.nodeValue = text.nodeValue.replace(whiteSpaceGroup, markGroup);
                            }
                        }
                    };
                    // The node, or a copy of it with the marks and the texts when it needs them.
                    var withMarks = function (node) {
                        if (!node || node.nodeType !== 1) return node;
                        var copy = null, copies, breaks = Element.prototype.querySelectorAll.call(node, 'br'), selector = whiteSpaceSelector();
                        var makeCopy = function () {
                            copy = document.implementation.createHTMLDocument('').importNode(node, true);
                            copies = Element.prototype.querySelectorAll.call(copy, 'br');
                        };
                        if (selector && Element.prototype.querySelector.call(node, node.nodeName === 'PRE' ? selector : 'pre ' + selector.split(',').join(',pre '))) {
                            makeCopy();
                            markPreTexts(copy, selector);
                        }
                        // The document of a role that is not trusted can hold an element that shows
                        // nothing, and TinyMCE removes the white space beside it (gapParts). Examples are
                        // a noscript element, and a param element that stood in a table cell.
                        if (Element.prototype.querySelector.call(node, 'script,style,title,meta,param,noscript')) {
                            if (!copy) makeCopy();
                            markGapsOfTree(copy);
                        }
                        for (var b = 0; b < breaks.length; b++) {
                            if (!ofContent(breaks[b])) continue;
                            if (!copy) makeCopy();
                            markAfterBreak(copies[b]);
                        }
                        return copy || node;
                    };
                    editor.serializer.serialize = function (node) {
                        var given = [].slice.call(arguments);
                        given[0] = copyForSerializer(node, withMarks);
                        var result = serialize.apply(this, given);
                        if (given[0] === node) return result;
                        result = dropBreakMarks(result);
                        if (typeof result === 'string') return unmarkGroups(result);
                        unmarkTree(result);
                        return result;
                    };
                });
            }

            // The paste listener calls this function before the paste plugin of TinyMCE parses a
            // paste. The editor of a trusted role gives it a body (below).
            var beforePasteParse = function () {};

            // The parser of TinyMCE reads only letters, digits, "_", ":" and "-" in an attribute
            // name. It made "click" of "@click", and two attributes of "x-on:click.prevent". The
            // editor of a trusted role gives that parser another name for such an attribute.
            // That name is this start, the mark of the editor and the code of each character.
            // - The carryNames function puts those names into markup. The restoreNames function
            //   puts the names of the author back into text.
            // - For another role, carryNames only keeps a tag open that a browser keeps open
            //   (openTags), and restoreNames changes nothing.
            var nameStart = 'data-cama-name-', carriedName = /^data-cama-name-[0-9a-z]+((?:-[0-9a-f]+)+)$/;
            // Content of another role, and a paste, can hold a name of that form with any codes.
            // Examples are the codes of "onerror" and of ">". The save scan permits a data- name
            // of that form. So the codes give a name only when it is one attribute name that
            // the parser of TinyMCE cannot read. Each other name of that form stays as it is.
            var plainName = /^[\w:\-]+$/, oneName = /^[^\t\n\f\r \/>][^\t\n\f\r \/>=]*$/;
            var writtenName = function (codes) {
                var name = '';
                codes = codes.slice(1).split('-');
                for (var i = 0; i < codes.length; i++) name += String.fromCharCode(parseInt(codes[i], 16));
                return oneName.test(name) && !plainName.test(name) ? name : null;
            };
            // The name of the author for a whole name of that form, from each editor. Only the
            // paste filter calls it, for a media placeholder. It then reads the name as each
            // pasted name.
            var nameOf = function (name) {
                var match = carriedName.exec(name);
                return (match && writtenName(match[1])) || name;
            };
            var carryNames = function (markup, special) { return openTags(markup, special); }, restoreNames = function (text) { return text; };
            // True for a text that starts with a line feed. The editor of a trusted role can write
            // a line feed as a text with its mark (below).
            // A text of markInPre in the place of that line feed counts too.
            var startsWithLineFeed = function (value) {
                return value.charAt(0) === '\n' || (value.indexOf(insertMark) === 0 && /[nr]/.test(value.charAt(insertMark.length)));
            };
            // The tree of the paste filter for the markup of a paste. After a code element in a pre
            // element, the parser of the filter makes one space of each group of white space. So the
            // markup gets the texts of markInPre first. The editor of a trusted role has a function of
            // its own (below).
            var parseForFilter = function (parse, markup, special) {
                var open = carryNames(markup, special), inPre = markInPre(open);
                if (inPre !== null) open = inPre;
                return parse(preOfSelection() ? open : markGaps(open, true));
            };
            // The markup as a browser reads it. The editor of a trusted role gives this function a body
            // (below). The editor of another role reads the markup as TinyMCE does.
            var asBrowserReads = function (markup) { return markup; };
            // At a save, the mark of an empty class attribute becomes that attribute again, unless
            // the element has a class of the author by then. Each other attribute with the name
            // of the mark goes.
            var emptyClassOf = function (node, name) {
                var attributes = node.attributes, own = isMarked(node.attr(name));
                var written = (node.attr('class') || '').replace(/(?:^|\s)mce-item-\w+(?!\S)/g, '');
                if (!own || written) { takeMarkOff(node, name); return; }
                if ('class' in attributes.map || authorValue(node.attr(name)) !== undefined) {
                    node.attr('class', '');
                    takeMarkOff(node, name);
                    return;
                }
                // The mark is in the place of the class attribute, and becomes it.
                for (var a = 0; a < attributes.length; a++) {
                    if (attributes[a].name === name) {
                        attributes[a].name = 'class';
                        attributes[a].value = '';
                    }
                }
                delete attributes.map[name];
                attributes.map['class'] = '';
            };
            // The paste filter calls this function for an a element of a paste that has content
            // and no href value. The editor of a trusted role gives it a body (below).
            var carryAnchor = function () { return false; };
            // Only the editor of a trusted role has comments of its own (below).
            // - editorComment is true for the text of such a comment.
            // - withoutComments gives the markup without those comments, and with the white space in the
            //   place of each text that stands for it.
            // - writtenComment gives the markup of a comment of the tree of TinyMCE. For a trusted role, it gives a
            //   comment that starts with "[CDATA[" the form that a save stores (commentMark, below).
            var editorComment = function () { return false; }, withoutComments = function (markup) { return markup; };
            var writtenComment = function (node) { return '<!--' + node.value + '-->'; };

            // The editor of a trusted role keeps each element, each attribute and each script URL.
            // Else the editor removes markup that the role wrote or chose to keep, also at each
            // save. Examples are an onerror attribute of an img element, a script element and a
            // javascript: URL.
            // - The other rules of the editor stay, for example b becomes strong.
            // - The editor also keeps a base element and a meta refresh, and they act in its
            //   document (intended). A base element changes the URLs of that document, and a
            //   refresh loads another page into the frame of the editor. The editor still
            //   returns the content that it had before that page.
            // - A script URL of an attribute stays through the allow_script_urls setting above, which
            //   each editor gets. A page that gives allow_script_urls: false thus gets the URL filter
            //   of TinyMCE also for a trusted role.
            if (trusted) {
                // TinyMCE moves the content out of an a element that has an id or a name attribute
                // and no href value. So <a id="x"><h2>Title</h2></a> became
                // <a id="x"></a><h2>Title</h2>. The editor of a trusted role keeps the content in
                // that element.
                // - The settings of the page win: allow_html_in_named_anchor: false gives that
                //   rule of TinyMCE.
                // - In its document, TinyMCE gives such an element a class that shows it as a
                //   small box, which the author cannot edit. An element with content now gets
                //   no such class. An element with no content keeps the class.
                // - The paste plugin parses a paste with a parser of its own, which has that rule.
                //   So the paste filter gives the id and name attributes of such an element another
                //   name (carryAnchor). The parse function of the editor puts the names back.
                if (!('allow_html_in_named_anchor' in editor.settings)) editor.settings.allow_html_in_named_anchor = true;
                // With the fix_list_elements setting of Camaleon, TinyMCE moves a list that is
                // directly in a ul or ol element into the li element before it. A browser keeps
                // such a list in its place, so the editor of a trusted role keeps it too.
                // - The settings of the page win: a page that gives fix_list_elements gets its value.
                // - TinyMCE can join a pasted list with the list of the caret, and read only the li
                //   elements of the pasted list. So such a paste into a list item still gets that
                //   repair (itemsOfPastedList, above). With content after the list, it does not join.
                if (!settings || !('fix_list_elements' in settings)) editor.settings.fix_list_elements = false;
                editor.on('VisualAid', function (e) {
                    var anchorClass = editor.settings.visual_anchor_class || 'mce-item-anchor';
                    if (!editor.settings.allow_html_in_named_anchor || !e.element || e.element.nodeType !== 1) return;
                    var marked = Element.prototype.querySelectorAll.call(e.element, 'a');
                    for (var i = 0; i < marked.length; i++) {
                        if (marked[i].firstChild && editor.dom.hasClass(marked[i], anchorClass)) editor.dom.removeClass(marked[i], anchorClass);
                    }
                });
                // Before a delete of the selected content, Chrome moves each style and link element of it to
                // the end of the editor. The page thus keeps its styles. With two such elements and no
                // node after the selection, Chrome 159 found the moved elements again and did not stop. The
                // tab then stayed busy, for example when the author selected all the content and typed.
                // - So a text node with no character goes after the content before such a delete. It is no
                //   content, and a save does not store it.
                // - TinyMCE makes most deletes itself, and needs no such node. For each other one, the
                //   browser fires a beforeinput event, or TinyMCE calls execCommand of the document.
                // - The document of an inline editor is the page, which stays when the page removes the editor.
                //   Such an editor has no body.
                var endOfContent = function () {
                    var body = editor.getBody(), last = body && body.lastChild;
                    if (!last || editor.selection.isCollapsed() || (nodeTypeOf(last) === 3 && !last.nodeValue)) return;
                    if (body.querySelectorAll('style,link').length > 1) body.appendChild(editor.getDoc().createTextNode(''));
                };
                editor.on('init', function () {
                    var doc = editor.getDoc(), execCommand = doc.execCommand;
                    doc.execCommand = function (command) {
                        if (/delete$/i.test(command)) endOfContent();
                        return execCommand.apply(this, arguments);
                    };
                    editor.dom.bind(editor.getBody(), 'beforeinput', endOfContent);
                });
                // TinyMCE gives all the schemas of the page one map of the elements that are
                // content, unless the settings name those elements. So the settings of this
                // editor name them, and its schema gets a map of its own. An svg or a math
                // element is content there: else the editor empties a paragraph that holds only
                // such an element.
                // After the Enter key, TinyMCE puts the caret before an element of a second map,
                // such as an img element. The settings name svg and math in that map too. Else
                // the caret went into the svg or math element.
                var defaultSchema = new tinymce.html.Schema(editor.settings);
                var withSvgAndMath = function (map) {
                    var names = [];
                    for (var name in map) if (name === name.toLowerCase()) names.push(name);
                    return names.concat('svg', 'math').join(',');
                };
                editor.settings.move_caret_before_on_enter_elements = withSvgAndMath(defaultSchema.getMoveCaretBeforeOnEnterElements());
                editor.settings.non_empty_elements = withSvgAndMath(defaultSchema.getNonEmptyElements());
                editor.on('PreInit', function () {
                    // Each element that the schema does not know, such as script, svg or a custom
                    // element. Then each attribute of the elements that the schema knows.
                    editor.schema.addValidElements('*[*]');
                    var elements = editor.schema.elements, children = editor.schema.children;
                    var anywhere = ['base', 'meta', 'link', 'title', 'style', 'script'];
                    // A plugin can call schema.addValidElements for an element after this setup.
                    // That call replaces the rule of the element, and with it this pattern. So
                    // each element gets the pattern again after such a call.
                    var anyAttribute = { pattern: /^/ };
                    var allowEachAttribute = function () {
                        for (var known in elements) {
                            var patterns = elements[known].attributePatterns = elements[known].attributePatterns || [];
                            if (patterns.indexOf(anyAttribute) < 0) patterns.push(anyAttribute);
                        }
                    };
                    allowEachAttribute();
                    var addValidElements = editor.schema.addValidElements;
                    editor.schema.addValidElements = function () {
                        var result = addValidElements.apply(this, arguments);
                        allowEachAttribute();
                        return result;
                    };
                    // A rule with a wildcard in its element name, such as "x-*[title]", is in a list
                    // that this setup cannot read. So each rule that the schema gives for an element
                    // gets the pattern at that time.
                    var getElementRule = editor.schema.getElementRule;
                    editor.schema.getElementRule = function () {
                        var rule = getElementRule.apply(this, arguments);
                        // For the name "constructor", TinyMCE gives the Object function.
                        if (rule && typeof rule === 'object') {
                            var rulePatterns = rule.attributePatterns = rule.attributePatterns || [];
                            if (rulePatterns.indexOf(anyAttribute) < 0) rulePatterns.push(anyAttribute);
                        }
                        return rule;
                    };
                    var headAnywhere = function () {
                        for (var parent in children) for (var c = 0; c < anywhere.length; c++) children[parent][anywhere[c]] = {};
                    };
                    headAnywhere();
                    // The style parser of the editor removes a script URL and an SVG data: URL from
                    // a style attribute. It also cuts a URL with no quotes at ";". For a trusted
                    // role, the parser keeps each URL and reads a URL with no quotes as a quoted
                    // URL.
                    // - The text of a CSS string is no URL, also after a quote with a backslash.
                    // - In a URL with no quotes, a bracket with no backslash before it is not valid
                    //   CSS. The parser still cuts such a URL (intended).
                    var styles = editor.dom.styles;
                    var styleParser = new tinymce.html.Styles({ allow_script_urls: true, url_converter: editor.convertURL, url_converter_scope: editor }, editor.schema);
                    // Puts each URL with no quotes in quotes. The loop reads each character one time:
                    // a regular expression needed seconds for a long value with many URL starts and
                    // no end. A CSS string ends at its quote, and a backslash takes the next
                    // character. A CSS string or a URL with no end stays as it is. A comment stays
                    // as it is too: with quotes in a comment, TinyMCE removed the next declaration.
                    // In a URL, a backslash and the character after it stay as they are, so a
                    // bracket after a backslash does not end the URL.
                    var quoteUrls = function (css) {
                        var text = String(css), out = '', i = 0, from = 0, open = {}, noEnd = false, space = /\s/;
                        while (i < text.length) {
                            var ch = text.charAt(i), j;
                            if ((ch === '"' || ch === "'") && !open[ch]) {
                                for (j = i + 1; j < text.length && text.charAt(j) !== ch; j++) if (text.charAt(j) === '\\') j++;
                                if (j < text.length) { i = j + 1; continue; }
                                open[ch] = true;
                            } else if (ch === '/' && text.charAt(i + 1) === '*') {
                                j = text.indexOf('*/', i + 2);
                                i = j < 0 ? text.length : j + 2;
                                continue;
                            } else if ((ch === 'u' || ch === 'U') && !noEnd && text.charAt(i + 3) === '(' && text.substr(i, 3).toLowerCase() === 'url') {
                                for (j = i + 4; j < text.length && space.test(text.charAt(j)); j++);
                                var first = text.charAt(j);
                                if (first !== '' && first !== '"' && first !== "'" && first !== ')') {
                                    var end = j;
                                    while (end < text.length && text.charAt(end) !== ')') end += text.charAt(end) === '\\' ? 2 : 1;
                                    if (end >= text.length) end = -1;
                                    if (end < 0) {
                                        noEnd = true;
                                    } else {
                                        // The white space before the bracket is no part of the URL. A
                                        // white-space character after a backslash is: the two stay.
                                        var last = end, slashes = 0;
                                        while (last > j && space.test(text.charAt(last - 1))) {
                                            for (slashes = 0; text.charAt(last - 2 - slashes) === '\\'; slashes++);
                                            if (slashes % 2) break;
                                            last--;
                                        }
                                        var url = text.slice(j, last).replace(/\\[\s\S]|'/g, function (part) { return part === "'" ? "\\'" : part; });
                                        out += text.slice(from, i) + "url('" + url + "')";
                                        i = from = end + 1;
                                        continue;
                                    }
                                }
                            }
                            i++;
                        }
                        return out + text.slice(from);
                    };
                    styles.parse = function (css) { return styleParser.parse(css && quoteUrls(css)); };
                    // TinyMCE makes a span element of a font or strike element, with a style parser
                    // of its own that removes those URLs. Each of its filters now puts back the
                    // declarations that it removed, in the sequence of the style before the filter.
                    // After a longhand such as background-color, a shorthand resets that longhand.
                    var keepDeclarations = function (filter) {
                        return function (nodes, name, args) {
                            var before = [], d;
                            // The first style attribute is the one that the filters keep (keepFirstAttributes).
                            for (d = 0; d < nodes.length; d++) {
                                keepFirstAttributes(nodes[d]);
                                before.push(styles.parse(nodes[d].attr('style')));
                            }
                            filter(nodes, name, args);
                            for (d = 0; d < nodes.length; d++) {
                                var after = styles.parse(nodes[d].attr('style')), kept = {}, lost = false, property;
                                for (property in before[d]) {
                                    var written = before[d][property];
                                    var stays = hasOwn(after, property) && (after[property] === written || !/url\(/i.test(written));
                                    kept[property] = stays ? after[property] : written;
                                    if (!stays) lost = true;
                                }
                                for (property in after) if (!hasOwn(kept, property)) kept[property] = after[property];
                                if (lost) nodes[d].attr('style', styles.serialize(kept));
                            }
                        };
                    };
                    // An old TinyMCE 4, such as 4.7.4, cannot give its lists of node filters. The
                    // font and strike filters then remove the URLs of a style attribute.
                    var nodeFilters = editor.parser.getNodeFilters ? editor.parser.getNodeFilters() : [];
                    for (var f = 0; f < nodeFilters.length; f++) {
                        if (nodeFilters[f].name !== 'font' && nodeFilters[f].name !== 'strike') continue;
                        for (var w = 0; w < nodeFilters[f].callbacks.length; w++) {
                            if (nodeFilters[f].callbacks[w] !== keepFirstOfEach) nodeFilters[f].callbacks[w] = keepDeclarations(nodeFilters[f].callbacks[w]);
                        }
                    }
                    // The editor removes an element of some kinds when it has no content, such as
                    // strong or table. An element of those kinds with an attribute now stays.
                    // - TinyMCE asks the isEmpty method of its node class if an element has
                    //   content. The wrapper of that method (below) finds content in an element
                    //   with an attribute of the content.
                    // - Each editor of the page calls that wrapper. It changes the result only for
                    //   the schema of a trusted editor, which has a mark ("cama kept").
                    // - After the Enter key, TinyMCE copies a format element with its attributes. A
                    //   save stores no such copy when the author types nothing in it
                    //   (onlyPlaceholder, below).
                    // True for an attribute of the content: an attribute that the editor writes at a
                    // save. TinyMCE keeps the value of a style attribute in a data-mce-style
                    // attribute, and the copy argument is that value.
                    var ofContent = function (name, value, copy, element) {
                        if (name === 'data-mce-tabindex') return true;
                        if (name.indexOf('data-mce-') === 0 || name === tokenName || (/^data-cama-(block|root|rest)$/.test(name) && authorValue(value) === undefined)) return false;
                        if (name === 'data-cama-paragraph') return value !== paragraph_mark;
                        if (name === 'class') return !value || value.replace(/(?:^|\s)mce-item-\w+(?!\S)/g, '').length > 0;
                        return name !== 'style' || !!(copy || styles.serialize(styles.parse(value), element));
                    };
                    // An element with a data-mce-type attribute is an element of TinyMCE, such as a
                    // selection mark.
                    var hasAttribute = function (node) {
                        if (node.type !== 1 || 'data-mce-type' in node.attributes.map) return false;
                        for (var i = 0; i < node.attributes.length; i++) {
                            var name = node.attributes[i].name;
                            if (ofContent(name, node.attributes[i].value, node.attributes.map['data-mce-' + name], node.name)) return true;
                        }
                        return false;
                    };
                    // The same test for an element of the document of the editor.
                    // A form element gives each of its controls as a property under the name of the
                    // control, also under the name "attributes". So this code reads and writes the
                    // attributes of an element of the document with the methods of the class. It
                    // calls the querySelector and getElementsByTagName methods of the class too.
                    // The child nodes, the parent and the siblings of a node have such readers too
                    // (domGetter, above).
                    var readAttributes = Object.getOwnPropertyDescriptor(Element.prototype, 'attributes') ||
                        Object.getOwnPropertyDescriptor(Node.prototype, 'attributes');
                    var attributesOf = function (element) {
                        return readAttributes && readAttributes.get ? readAttributes.get.call(element) : element.attributes;
                    };
                    var domHasAttribute = function (element) {
                        var attributes = attributesOf(element);
                        if (attributes.getNamedItem('data-mce-type')) return false;
                        for (var i = 0; i < attributes.length; i++) {
                            var name = attributes[i].name, kept = attributes.getNamedItem('data-mce-' + name);
                            if (ofContent(name, attributes[i].value, kept && kept.value, String(element.nodeName).toLowerCase())) return true;
                        }
                        return false;
                    };
                    Object.defineProperty(editor.schema.getNonEmptyElements(), 'cama kept', {
                        value: { schema: editor.schema, hasAttribute: hasAttribute, inInsert: function () { return !!insert; } }
                    });
                    var nodeClass = tinymce.html.Node.prototype;
                    if (!nodeClass.camaIsEmpty) {
                        nodeClass.camaIsEmpty = nodeClass.isEmpty;
                        nodeClass.isEmpty = function (nonEmpty, whitespace, predicate) {
                            // In an insert, TinyMCE makes a copy of an element, with no parent. That
                            // copy gets the answer of TinyMCE.
                            var marked = nonEmpty && nonEmpty['cama kept'], inInsert = marked && marked.inInsert();
                            var kept = (this.parent || !inInsert) && marked;
                            var rule = kept && kept.schema.getElementRule(this.name);
                            if (!rule || !(rule.removeEmpty || predicate)) return this.camaIsEmpty(nonEmpty, whitespace, predicate);
                            // True for an element of the other kinds in an insert (above).
                            var ofInsert = inInsert && !rule.removeEmpty && !rule.paddEmpty;
                            return !(rule.removeEmpty && this.parent && kept.hasAttribute(this)) && this.camaIsEmpty(nonEmpty, whitespace, function (node) {
                                return (kept.hasAttribute(node) && (!ofInsert || 'data-mce-fragment' in node.attributes.map)) || !!(predicate && predicate(node));
                            });
                        };
                    }
                    // TinyMCE removes or moves an element where its rules do not permit it, such as
                    // an a element around a div element. The attributes of a removed element go with
                    // it. The editor of a trusted role keeps such an element in its place.
                    // - While the editor reads content, writes content, pastes or inserts at the
                    //   caret, each element can hold more. It can also hold each element that the
                    //   HTML parser of a browser keeps there (browserKeeps). At other times the
                    //   rules of TinyMCE apply, so the commands of the editor do not change.
                    // - Where that parser moves or ignores an element, the rule of TinyMCE stays. A
                    //   probe of each pair of element names in Chrome 158 gave the pairs.
                    // - An insert of a block at the caret still splits the inline elements around
                    //   the caret. Those elements keep the rules of TinyMCE for that insert
                    //   (limitsBlocks).
                    var parserMoves = /^(table|thead|tbody|tfoot|tr|colgroup|keygen)$/, heading = /^h[1-6]$/;
                    var parserIgnores = /^(caption|col|colgroup|tbody|td|tfoot|th|thead|tr|html|head|body)$/;
                    var term = /^d[dt]$/, inSelect = /^(select|optgroup|option)$/;
                    // True when the HTML parser of a browser keeps the child in the parent. The two names
                    // decide. So a pair that the parser moves only in some places is false, such as an
                    // input element in an option element.
                    var browserKeeps = function (parent, child) {
                        if (parserIgnores.test(child)) return false;
                        if (parent === 'p') return !closesParagraph.test(child);
                        if (parent === child && /^(a|form|li)$/.test(child)) return false;
                        if ((heading.test(parent) && heading.test(child)) || (term.test(parent) && term.test(child))) return false;
                        if (!inSelect.test(parent)) return true;
                        if (/^(select|input)$/.test(child) || (parent === 'option' && child === 'option')) return false;
                        return parent === 'select' || !/^(hr|optgroup)$/.test(child);
                    };
                    var strictRules = {}, looseRules = {}, ruleSizes = {}, anyBlock = [], rulesNow = null;
                    // A plugin can change the child rules of the schema after this setup, for
                    // example with addCustomElements. So before each use, the two sets are made
                    // again when the rules of TinyMCE changed. A change is another object for a
                    // name, or another number of children.
                    //
                    // The parse function gives a copy of the rule of a div element to each element that
                    // the schema does not know (below). The unknownRules map holds each such copy and its
                    // number of children. For all of those names as a parent, browserKeeps gives one
                    // answer. So one second rule serves all of them. With a second rule for each name,
                    // markup with thousands of names stopped the editor.
                    var unknownRules = {}, unknownLoose = null, keeps = {};
                    var addUnknown = function (name) {
                        var rule = tinymce.extend({}, rulesNow === null ? children.div : strictRules.div);
                        children[name] = rule;
                        unknownRules[name] = { rule: rule, size: Object.keys(rule).length };
                    };
                    var readRules = function () {
                        var ruleName, childName, changed = false;
                        for (ruleName in children) {
                            if (children[ruleName] !== strictRules[ruleName] || Object.keys(children[ruleName]).length !== ruleSizes[ruleName]) changed = true;
                        }
                        if (!changed) return;
                        // The rule of a div element can be another one now, so each such name gets a new
                        // copy. A rule that a plugin changed or replaced is a rule of its own from then.
                        for (ruleName in unknownRules) {
                            var copy = unknownRules[ruleName];
                            if (children[ruleName] === copy.rule && Object.keys(copy.rule).length === copy.size) addUnknown(ruleName);
                            else delete unknownRules[ruleName];
                        }
                        strictRules = {}; looseRules = {}; ruleSizes = {}; anyBlock = []; unknownLoose = null;
                        for (ruleName in children.div) if (closesParagraph.test(ruleName)) anyBlock.push(ruleName);
                        for (ruleName in children) {
                            strictRules[ruleName] = looseRules[ruleName] = children[ruleName];
                            ruleSizes[ruleName] = Object.keys(children[ruleName]).length;
                            if (parserMoves.test(ruleName)) continue;
                            if (unknownLoose && hasOwn(unknownRules, ruleName)) {
                                looseRules[ruleName] = unknownLoose;
                                continue;
                            }
                            looseRules[ruleName] = tinymce.extend({}, children[ruleName]);
                            for (childName in children) {
                                if (browserKeeps(ruleName, childName)) looseRules[ruleName][childName] = keeps;
                            }
                            if (hasOwn(unknownRules, ruleName)) unknownLoose = looseRules[ruleName];
                        }
                    };
                    readRules();
                    // strictNames: null for the rules of TinyMCE, else the names that keep them.
                    var setRules = function (strictNames) {
                        if (rulesNow === null) readRules();
                        rulesNow = strictNames;
                        for (var n in strictRules) children[n] = !strictNames || strictNames[n] === true ? strictRules[n] : looseRules[n];
                    };
                    // The open times of the rules, in the sequence of their start. The last one
                    // gives the rules that apply. A listener can end the time of a paste during a
                    // save. So the end of a time removes only that time from the list.
                    var ruleTimes = [];
                    var startRules = function (strictNames) {
                        var time = { names: strictNames };
                        ruleTimes.push(time);
                        setRules(strictNames);
                        return time;
                    };
                    var endRules = function (time) {
                        ruleTimes.splice(ruleTimes.indexOf(time), 1);
                        setRules(ruleTimes.length ? ruleTimes[ruleTimes.length - 1].names : null);
                    };
                    var withRules = function (strictNames, call) {
                        var time = startRules(strictNames);
                        try { return call(); } finally { endRules(time); }
                    };
                    // A plugin can change the child rules while the second set applies, for example
                    // in a paste listener or in a node filter. The change then went into the second
                    // set, and the rules of TinyMCE lost it when the second set ended. So such a
                    // call runs against the rules of TinyMCE: the second set stops for the call,
                    // and setRules makes both sets again after it.
                    // - The setValidElements method removes each rule of the schema, and puts the
                    //   child rules of TinyMCE back. So the wrapper adds the rules of this setup again.
                    var setValidElements = editor.schema.setValidElements;
                    editor.schema.setValidElements = function () {
                        setValidElements.apply(this, arguments);
                        editor.schema.addValidElements('*[*]');
                        headAnywhere();
                    };
                    tinymce.each(['addValidChildren', 'addCustomElements', 'setValidElements'], function (name) {
                        var change = editor.schema[name];
                        editor.schema[name] = function () {
                            if (rulesNow === null) return change.apply(this, arguments);
                            var names = rulesNow;
                            setRules(null);
                            try { return change.apply(this, arguments); } finally { setRules(names); }
                        };
                    });
                    // The paste plugin of TinyMCE parses each paste with a parser of its own, after
                    // the paste listeners. Its rules removed an element that holds a block from a
                    // paste. So the second set of rules applies from the paste listener of Camaleon
                    // to the insert of the paste. The timer ends that time when no insert follows.
                    // - A later paste listener can run another command before that insert. That
                    //   command gets the rules of TinyMCE, and the second set applies again after
                    //   its ExecCommand event.
                    var pasteParse = null;
                    var endPasteParse = function () {
                        if (!pasteParse) return;
                        var ended = pasteParse;
                        pasteParse = null;
                        while (ended.commands.length) endRules(ended.commands.pop());
                        endRules(ended.time);
                    };
                    var suspendPasteParse = function () {
                        if (pasteParse) pasteParse.commands.push(startRules(null));
                    };
                    var resumePasteParse = function () {
                        if (pasteParse && pasteParse.commands.length) endRules(pasteParse.commands.pop());
                    };
                    var parseWithPasteRules = parseOfPaste;
                    parseOfPaste = function (markup) {
                        return withRules({}, function () { return parseWithPasteRules(markup); });
                    };
                    beforePasteParse = function () {
                        // A listener of a paste can start this paste. The time of the first one then ends.
                        endPasteParse();
                        var started = pasteParse = { time: startRules({}), commands: [] };
                        tinymce.util.Delay.setEditorTimeout(editor, function () { if (pasteParse === started) endPasteParse(); }, 0);
                    };
                    // A p element cannot hold a block: a browser ends the p element before the block
                    // and makes copies of the elements between them. TinyMCE puts a p element around
                    // an inline element at the top level, also when that element holds a block.
                    // - The editor thus makes a div element of a p element that holds a block in an
                    //   inline element, with a mark. A p element of the content gets the same change.
                    // - At a save, a div element with the mark and no other attribute goes when
                    //   each of its children holds a block. The content then is as it was stored.
                    //   Else the div element stays, and only the mark goes.
                    // - Each editor removes the mark at a save, because a copy can bring it there.
                    // - In an insert, only a p element that held no content before the insert gets
                    //   the mark. TinyMCE marks each element of an insert.
                    var ofTinymce = function (node) {
                        return node.type === 1 && ('data-mce-type' in node.attributes.map || 'data-mce-bogus' in node.attributes.map);
                    };
                    // A comment with a mark of the editor (spaceMark and breakComment, below) is no
                    // content either. A non-breaking space is content.
                    var blank = function (node) {
                        return (node.type === 3 && !/[^ \t\r\n]/.test(unshield(node.value))) || (node.type === 8 && (node.value === spaceMark || node.value === breakComment));
                    };
                    var onlyTheInsert = function (node) {
                        for (var child = node.firstChild; child; child = child.next) {
                            if (blank(child) || ofTinymce(child) || child.name === 'br') continue;
                            if (child.type !== 1 || !('data-mce-fragment' in child.attributes.map)) return false;
                        }
                        return true;
                    };
                    var blockParagraphs = function (mark) {
                        return function (nodes) {
                            if (rulesNow === null) return;
                            for (var i = 0; i < nodes.length; i++) {
                                if (!holdsBlock(nodes[i])) continue;
                                nodes[i].name = 'div';
                                if (mark && (!insert || onlyTheInsert(nodes[i]))) nodes[i].attr('data-cama-block', withMark(nodes[i].attr('data-cama-block')));
                            }
                        };
                    };
                    editor.parser.addNodeFilter('p', blockParagraphs(true));
                    editor.serializer.addNodeFilter('p', blockParagraphs(false));
                    // True when empty paragraphs stand after the element, and no inline element after them.
                    // A save writes such a paragraph as a br element.
                    var linesAfter = function (block) {
                        for (var next = block.next, found = false; next; next = next.next) {
                            if (blank(next) || indentMarkOf(next) !== undefined) continue;
                            if (next.name !== 'p' || hasAttribute(next) || !holdsNothing(next)) break;
                            // A save removes the empty part of an insert.
                            if (!isMarked(next.attr('data-cama-rest'))) found = true;
                        }
                        return found && !(next && next.type === 1 && !tinymceBlock(next.name) && !closesParagraph.test(next.name));
                    };
                    editor.serializer.addNodeFilter('div', function (nodes, name, args) {
                        // The last element goes first, because linesAfter reads what stands after an element.
                        nextBlock: for (var i = nodes.length - 1; i >= 0; i--) {
                            var block = nodes[i], lines = [], a, child;
                            if (!block.parent || block.attr('data-cama-block') !== editorMark) continue;
                            for (a = 0; a < block.attributes.length; a++) {
                                if (!/^data-(cama-block$|mce-)/.test(block.attributes[a].name)) continue nextBlock;
                            }
                            // TinyMCE removes the last br element of a block that has no attribute
                            // of the content.
                            var last = block.lastChild && block.lastChild.name === 'br' && !hasAttribute(block.lastChild) ? block.lastChild : null;
                            // At the next read, inline elements side by side (a run) get one p element. It
                            // becomes a div element again only when one of them ends a p element.
                            // - An svg element whose blocks are all in a foreignObject element ends none. So
                            //   a run of only such elements keeps the div element. "run" is 1 for such a
                            //   run, and 2 for a run with an element that ends a p element.
                            // - A save writes an empty paragraph as a br element. Such a br element in a run
                            //   keeps no div element, and becomes an empty paragraph again (lines).
                            // - TinyMCE removes a br element at the end of a run at the next read. So such a
                            //   br element keeps the div element (trailing and linesAfter).
                            var run = 0, trailing = false;
                            for (child = block.firstChild; child; child = child.next) {
                                if (blank(child) || ofTinymce(child) || child === last) continue;
                                var isBlock = child.type === 1 && closesParagraph.test(child.name), isLine = child.name === 'br' && !hasAttribute(child);
                                if (child.type !== 1 || !(isBlock || isLine || holdsBlock(child)) || (isBlock && run === 1)) continue nextBlock;
                                if (isLine) lines.push(child);
                                trailing = isLine;
                                run = isBlock ? 0 : run === 2 || endsParagraph(child) ? 2 : 1;
                            }
                            if (run === 1 || trailing || (run && linesAfter(block))) continue;
                            for (a = 0; a < lines.length && !args.no_events && args.format !== 'tree'; a++) {
                                var line = new tinymce.html.Node('p', 1);
                                line.attr('data-cama-paragraph', paragraph_mark);
                                // The serializer writes a line feed there.
                                if (lines[a].prev && lines[a].prev.type === 3) lines[a].prev.remove();
                                lines[a].replace(line);
                            }
                            if (last) last.remove();
                            // The indent marks of an element that the save does not write (below).
                            if (indentMarkOf(block.prev) === indentStart) block.prev.remove();
                            if (indentMarkOf(block.next) === indentEnd) block.next.remove();
                            block.unwrap();
                        }
                    });
                    // TinyMCE puts a p element around each top-level node that is no block for it, at
                    // each change of the selection. The editor of a trusted role keeps a script,
                    // style, title, meta or param element at the top level. A save then stored that p
                    // element. TinyMCE also set the selection again with the offsets from before its
                    // change, which stopped with an error for two such elements.
                    // - So this listener runs before the listener of TinyMCE. It puts each run of
                    //   such elements into a p element with a mark, and TinyMCE finds none to move.
                    // - At a save, a p element with the mark and no other attribute goes when it
                    //   holds only such elements. Else only the mark goes.
                    // - Each editor removes the mark at a save, because a copy can bring it there.
                    // - TinyMCE adds an undo level after a command, and then fires the NodeChange event. So the
                    //   listener runs after a command too. Else a paste that left such an element at the top
                    //   level gave two undo levels, with and without that p element.
                    var looseAtTop = /^(script|style|title|meta|param)$/i;
                    editor.on('NodeChange ExecCommand', function () {
                        // With the forced_root_block setting off, TinyMCE puts no element there.
                        if (!editor.settings.forced_root_block) return;
                        var body = editor.getBody(), node = body && body.firstChild, run = null, next;
                        for (; node; node = next) {
                            next = nextOf(node);
                            if (nodeTypeOf(node) !== 1 || !looseAtTop.test(nodeNameOf(node))) { run = null; continue; }
                            if (!run) {
                                run = editor.dom.create('p', { 'data-cama-root': editorMark });
                                Node.prototype.insertBefore.call(body, run, node);
                            }
                            Node.prototype.appendChild.call(run, node);
                        }
                    }, true);
                    editor.serializer.addNodeFilter('p', function (nodes) {
                        nextRoot: for (var i = 0; i < nodes.length; i++) {
                            var block = nodes[i], a, child;
                            if (!block.parent || block.attr('data-cama-root') !== editorMark) continue;
                            for (a = 0; a < block.attributes.length; a++) {
                                if (!/^data-(cama-root$|cama-paragraph$|mce-)/.test(block.attributes[a].name)) continue nextRoot;
                            }
                            for (child = block.firstChild; child; child = child.next) {
                                if (blank(child) || ofTinymce(child)) continue;
                                if (child.type !== 1 || !looseAtTop.test(child.name)) continue nextRoot;
                            }
                            block.unwrap();
                        }
                    });
                    // True for an element that takes text in the rules of TinyMCE, and not each block
                    // that the second set permits there. Examples are a heading, a pre element and
                    // a caption element.
                    var limitsBlocks = function (name) {
                        var strict = strictRules[name], loose = looseRules[name];
                        if (!strict || !strict['#text']) return false;
                        for (var b = 0; b < anyBlock.length; b++) if (loose[anyBlock[b]] && !strict[anyBlock[b]]) return true;
                        return false;
                    };
                    // The names that keep the rules of TinyMCE for an insert. They are the inline
                    // elements around the caret, and the first block around it when limitsBlocks is
                    // true for that block. An element that holds a block ends the names.
                    var aroundTheCaret = function () {
                        var names = {}, body = editor.getBody(), node = editor.selection.getNode();
                        for (; node && node !== body && node.nodeType === 1; node = node.parentNode) {
                            var name = node.nodeName.toLowerCase();
                            // An element of svg or MathML keeps no rule of TinyMCE. With those rules, TinyMCE
                            // moved an element of svg out of a g element at the caret.
                            if (spaceOfElement(node) !== htmlSpace) continue;
                            if (anyBlock.length && Element.prototype.querySelector.call(node, anyBlock.join(','))) break;
                            if (editor.dom.isBlock(node)) {
                                if (limitsBlocks(name)) names[name] = true;
                                break;
                            }
                            names[name] = true;
                        }
                        return names;
                    };
                    // The code below handles the names of the attributes (above). The parser of
                    // TinyMCE reads markup in three places: the content that the editor gets, a
                    // paste, and the document at a save. The mark of the editor in a name is a new
                    // random value for each editor, so each editor puts back only its own names.

                    // The parser of TinyMCE removes the white space directly before a block. A pre
                    // and a code element show each space and each line feed, and the second set
                    // of rules keeps a block there. So that white space stays in such an element.
                    // - A comment with the mark of the editor goes between that white space and the
                    //   start tag of the block (carryNames). The copy for the serializer gets it too.
                    // - TinyMCE can read broken markup in another way than carryNames. So the tree
                    //   decides: a comment with no pre or code element around it goes with the
                    //   white space before it (dropMarks).
                    var spaceMark = 'cama-space-' + paragraph_mark, spaceComment = '<!--' + spaceMark + '-->';
                    // A browser reads "<![CDATA[x]]>" as a comment in an element of HTML. In an element of SVG or
                    // MathML, it reads a CDATA section, and a page shows the text of that section. The parser of
                    // TinyMCE changes each section into a comment that starts with "[CDATA[", and its serializer
                    // changes each such comment into a section. So the editor stored some comments in a form that
                    // a page shows:
                    // - The parser removes a formatting element that holds only a section, such as b. In a
                    //   foreignObject element, a browser then reads the section as text.
                    // - A comment such as "<!--[CDATA[x]]-->" in an svg element became a section.
                    // - A comment such as "<!--[CDATA[a>b]]-->" in an element of HTML became a section, and a
                    //   browser ends that section at the first ">".
                    // So each comment that a browser reads as a comment gets a mark at the start of its text
                    // (carryNames, commentMark). A section that a browser reads as a comment becomes such a
                    // comment too, and the parser then keeps the formatting element around it.
                    // - The serializer removes the mark. It writes a section only where a browser reads that
                    //   section as the same comment. That place is an element of HTML, and the text must end with
                    //   "]]" and hold no ">". In each other case, the serializer writes a comment (storedComment).
                    // - TinyMCE parses the markup of an insert two times, and the second parse reads a section
                    //   of the first one as a comment. So a section that the parser of the editor reads gets a
                    //   mark of its own (sectionMark). The serializer always writes a section for that mark.
                    // - The filter of TinyMCE for a section runs before the filter that adds sectionMark. The
                    //   filter of TinyMCE for a comment reads no comment with a mark.
                    // - TinyMCE reads no comment in the raw text of an element such as an svg title element. It
                    //   reads none in the value of a processing instruction either. An insert at a caret in such
                    //   an element puts a comment with a mark there. TinyMCE can also read markup with such a
                    //   comment into an instruction. So the serializer removes the mark from those comments too
                    //   (the init listener below, withoutComments). In that raw text, it writes the comment of a
                    //   section as a section again.
                    // - Limit: a script that reads the editor document with the "raw" format gets the marks.
                    var commentMark = 'cama-comment-' + paragraph_mark + ':', sectionMark = 'cama-section-' + paragraph_mark + ':';
                    // TinyMCE can read a start tag that the step for the marks does not read. A mark can then go
                    // into the text of an element of HTML such as textarea. So the parser removes the marks from
                    // each raw text that it reads (dropMarks). There, the comment of a section has a second mark
                    // (sectionOrigin), and that text gets the section back. A browser writes the text of a
                    // textarea element with character references, so the marks leave that form too.
                    var sectionOrigin = 'of-section:';
                    var markedSection = new RegExp('<!--' + sectionMark + '\\[CDATA\\[([\\s\\S]*?)\\]\\]-->', 'g');
                    var madeOfSection = new RegExp('(<|&lt;)!--' + commentMark + sectionOrigin + '\\[CDATA\\[([\\s\\S]*?)\\]\\]--(>|&gt;)', 'g');
                    var textWithoutMarks = function (value) {
                        return value.replace(madeOfSection, function (all, start, inner, end) { return start + '![CDATA[' + inner + ']]' + end; })
                            .replace(markedSection, function (all, inner) { return '<![CDATA[' + inner + ']]>'; })
                            .split('!--' + commentMark).join('!--');
                    };
                    editor.parser.addNodeFilter('#cdata', function (nodes) {
                        for (var i = 0; i < nodes.length; i++) {
                            if (nodes[i].type === 8 && nodes[i].value.indexOf('[CDATA[') === 0) nodes[i].value = sectionMark + nodes[i].value;
                        }
                    });
                    // The form that a save gives a comment with a mark: true for a section, and the text. The
                    // result is null for a comment with no mark.
                    var storedComment = function (node) {
                        var ofSection = node.value.indexOf(sectionMark) === 0;
                        if (!ofSection && node.value.indexOf(commentMark) !== 0) return null;
                        var text = node.value.slice((ofSection ? sectionMark : commentMark).length);
                        if (!ofSection && text.indexOf(sectionOrigin) === 0) text = text.slice(sectionOrigin.length);
                        var section = ofSection || (/\]\]$/.test(text) && text.indexOf('>') < 0 && !(node.parent && node.parent.type === 1 && notHtml(node.parent)));
                        return [section, section ? text.replace(/^\[CDATA\[|\]\]$/g, '') : text];
                    };
                    editor.serializer.addNodeFilter('#comment', function (nodes) {
                        for (var i = 0; i < nodes.length; i++) {
                            var node = nodes[i], stored = node.type === 8 ? storedComment(node) : null;
                            if (!stored) continue;
                            node.value = stored[1];
                            if (stored[0]) {
                                node.name = '#cdata';
                                node.type = 4;
                            }
                        }
                    });
                    // A plugin can give the schema more elements with raw text in a later PreInit listener. So this
                    // filter gets its names at the init event.
                    editor.on('init', function () {
                        var names = [];
                        tinymce.each(editor.schema.getSpecialElements(), function (pattern, name) { names.push(name); });
                        editor.serializer.addNodeFilter(names.join(','), function (nodes) {
                            for (var n = 0; n < nodes.length; n++) {
                                var text = nodes[n].firstChild;
                                if (!text || text.type !== 3 || text.value.indexOf('!--cama-') < 0) continue;
                                text.value = textWithoutMarks(text.value);
                            }
                        });
                    });
                    writtenComment = function (node) {
                        var stored = storedComment(node);
                        if (!stored) return '<!--' + node.value + '-->';
                        return stored[0] ? '<![CDATA[' + stored[1] + ']]>' : '<!--' + stored[1] + '-->';
                    };
                    // The parser of TinyMCE reads six elements that show nothing as blocks. So it
                    // removed the white space beside such an element between two words, and the
                    // words stood together on the page. The serializer wrote a line feed before
                    // and after three of them, which a page shows as a space.
                    // - carryNames puts the comment of spaceMark between such an element and white
                    //   space that is content. The copy for the serializer gets the same comment.
                    // - White space is content beside a text or an inline element. White space
                    //   between such an element and a block stays formatting, and goes as before.
                    // - A wbr mark takes the line feed of the serializer at such a side (indentMarks).
                    // - Such elements can stand side by side, also with a comment between them. Each
                    //   test reads through them to the text or the element at the other side.
                    // TinyMCE moves a block out of a p element, and removes a part of that p element
                    // that holds only a br element. It tests that part by the name of its one
                    // child, so the isEmpty wrapper cannot answer. A br element with an attribute
                    // went that way, such as <br style="clear: both"> after a block.
                    // - carryNames puts a comment with the mark of the editor after such a br
                    //   element. It does so when an end tag, a block or the end of the markup
                    //   follows that element. The part then holds two nodes, and stays.
                    // - An attribute with a data-mce- name is no attribute of the content.
                    var breakComment = 'cama-br-' + paragraph_mark;
                    // The parser of TinyMCE keeps the white space in a pre element, a code element
                    // and the other white-space elements of the schema. It has one state for
                    // that, and the end of each such element sets the state off, also in another
                    // such element. After an inner element, the parser thus made one space of
                    // each group of white space in the outer element.
                    // - carryNames writes each group of white space as a text with the mark of the
                    //   editor (shield). It does so in an outer element that holds an inner one.
                    //   restoreNames puts the white space back. The copy for the serializer gets
                    //   the same texts.
                    // - TinyMCE can read broken markup in another way than carryNames. So the tree
                    //   decides: with such a text in no white-space element, the editor parses the
                    //   markup again without the texts.
                    // - The paste filter gets those texts too, so a paste without its items keeps
                    //   that white space.
                    var shieldStart = '_cama-ws-' + paragraph_mark + '-';
                    var shielded = new RegExp(shieldStart + '([sntr]+)_', 'g');
                    var shield = function (run) { return shieldStart + lettersOf(run) + '_'; };
                    var unshield = function (text) {
                        if (text.indexOf(shieldStart) < 0) return text;
                        return text.replace(shielded, function (all, letters) {
                            var run = '';
                            for (var c = 0; c < letters.length; c++) run += characterOf[letters.charAt(c)];
                            return run;
                        });
                    };
                    startsWithLineFeed = function (value) {
                        return value.charAt(0) === '\n' || (value.indexOf(shieldStart) === 0 && /[nr]/.test(value.charAt(shieldStart.length)));
                    };
                    // True when TinyMCE read a text with the mark outside each white-space element.
                    var shieldOutside = function (root) {
                        var whiteSpace = editor.schema.getWhiteSpaceElements();
                        for (var node = root; node; node = node.walk()) {
                            if (node.type !== 3 || node.value.indexOf(shieldStart) < 0) continue;
                            var inside = false;
                            for (var up = node.parent; up && !inside; up = up.parent) inside = hasOwn(whiteSpace, up.name);
                            if (!inside) return true;
                        }
                        return false;
                    };
                    parseForFilter = function (parse, markup, special) { return parse(carryNames(markup, special, true, false, sidesOfCaret())); };
                    editorComment = function (value) { return value === spaceMark || value === breakComment; };
                    withoutComments = function (markup) {
                        return textWithoutMarks(unshield(String(markup).split(spaceComment).join('').split('<!--' + breakComment + '-->').join('')));
                    };
                    var dropMarks = function (root) {
                        var marks = [], node, m;
                        for (node = root; node; node = node.walk()) {
                            if (node.type === 8 && (node.value === spaceMark || node.value === breakComment)) marks.push(node);
                            // TinyMCE can read the markup after an instruction such as <?php ?> into it.
                            if (node.type === 7 && node.value) node.value = withoutComments(node.value);
                            if (node.type === 3 && node.raw && node.value.indexOf('!--cama-') >= 0) node.value = textWithoutMarks(node.value);
                        }
                        for (m = 0; m < marks.length; m++) {
                            // The white space before an element that shows nothing stays (showsNoContent).
                            var marked = marks[m].next, inside = marks[m].value === breakComment || (!!marked && marked.type === 1 && showsNoContent.test(marked.name));
                            for (node = marks[m].parent; node && !inside; node = node.parent) inside = node.name === 'pre' || node.name === 'code';
                            for (var text = marks[m].prev; !inside && text && text.type === 3;) {
                                var kept = text.value.slice(0, endOfText(text.value));
                                if (kept.length > 0) { text.value = kept; break; }
                                var before = text.prev;
                                text.remove();
                                text = before;
                            }
                            marks[m].remove();
                        }
                    };
                    var ownStart = nameStart + paragraph_mark + '-';
                    var ownName = new RegExp(nameStart + paragraph_mark + '((?:-[0-9a-f]+)+)', 'g');
                    var ownWholeName = new RegExp('^' + nameStart + paragraph_mark + '((?:-[0-9a-f]+)+)$');
                    var carried = function (name) {
                        var codes = [];
                        for (var i = 0; i < name.length; i++) codes.push(name.charCodeAt(i).toString(16));
                        return ownStart + codes.join('-');
                    };
                    // The id and name attributes of an a element with the names that the paste
                    // plugin gets for them (above). Only this editor makes these two names.
                    var anchorNames = {};
                    anchorNames[carried('id')] = 'id';
                    anchorNames[carried('name')] = 'name';
                    var carriedAnchorName = new RegExp('(?:' + carried('id') + '|' + carried('name') + ')(?!-?[0-9a-f])', 'g');
                    var restoreAnchors = function (markup) {
                        markup = String(markup);
                        return markup.indexOf(ownStart) < 0 ? markup : markup.replace(carriedAnchorName, function (name) { return anchorNames[name]; });
                    };
                    carryAnchor = function (node) {
                        var changed = false;
                        if (!editor.settings.allow_html_in_named_anchor) return false;
                        for (var i = 0; i < node.attributes.length; i++) {
                            var attribute = node.attributes[i];
                            if (attribute.name !== 'id' && attribute.name !== 'name') continue;
                            delete node.attributes.map[attribute.name];
                            attribute.name = carried(attribute.name);
                            node.attributes.map[attribute.name] = attribute.value;
                            changed = true;
                        }
                        return changed;
                    };
                    // The parser of TinyMCE searches the text of a start tag for "data-mce-type".
                    // TinyMCE gives an attribute with that name to its own elements, such as a
                    // selection mark. When it finds that text, also in a value, it removes each URL
                    // attribute and each on* attribute of the element.
                    // - carryNames gives that parser another text in its place (typeMask), and
                    //   the editor puts the text of the author back, as for a name.
                    // - An element of TinyMCE has an attribute with that name and the value
                    //   "bookmark" or "format-caret". A start tag with such an attribute stays
                    //   as it is.
                    // - carryNames removes an attribute with that name and another value, and the
                    //   element keeps its other attributes. TinyMCE removes that attribute at
                    //   each save. The editor does not store it: in the editor of another role,
                    //   an element with that attribute skips the attribute rules of TinyMCE.
                    var typeText = 'data-mce-type', typeMask = 'data-cama-type-' + paragraph_mark;
                    var ownType = /^(bookmark|format-caret)$/;
                    // A filter of the serializer of TinyMCE removes an href or src attribute with
                    // an empty value at each save, and no setting stops it. So the copy for the
                    // serializer holds this text as the value of such an attribute, and the
                    // editor removes the text from the result.
                    var emptyUrl = 'data-cama-empty-' + paragraph_mark;
                    var unmasked = function (text) { return text.split(typeMask).join(typeText).split(emptyUrl).join(''); };
                    // A browser ends the name of an element only at a white-space character of HTML,
                    // at "/" or at ">". TinyMCE also ends it at a character such as U+00A0, and reads
                    // the rest of the name as attributes. So a tag with such a name was an element
                    // with no attribute for a browser, and an img element with a handler for
                    // TinyMCE. The parser of TinyMCE gets another name for such an element: this
                    // start, the mark of the editor and the code of each character. The editor puts
                    // the name of the author back, as for an attribute name.
                    var tagStartText = 'cama-tag-' + paragraph_mark + '-';
                    var shorterName = /^[A-Za-z][A-Za-z0-9\-_:.]*[^\S\t\n\f\r ]/;
                    var ownTag = new RegExp('cama-tag-' + paragraph_mark + '((?:-[0-9a-f]+)+)', 'g');
                    var ownWholeTag = new RegExp('^cama-tag-' + paragraph_mark + '((?:-[0-9a-f]+)+)$');
                    var carriedTag = function (name) {
                        var codes = [];
                        for (var i = 0; i < name.length; i++) codes.push(name.charCodeAt(i).toString(16));
                        return tagStartText + codes.join('-');
                    };
                    // The serializer of TinyMCE makes a span element of each font element. A browser moves
                    // such a span element out of an svg or math element. So the serializer gets a cama-tag-
                    // name for an SVG or a MathML font element too.
                    // The element name that the codes of a cama-tag- name give. Null when the codes give
                    // another text, which content of another role can hold.
                    var writtenTag = function (codes) {
                        var name = '';
                        codes = codes.slice(1).split('-');
                        for (var i = 0; i < codes.length; i++) name += String.fromCharCode(parseInt(codes[i], 16));
                        return name === 'font' || (shorterName.test(name) && !/[\t\n\f\r \/>]/.test(name)) ? name : null;
                    };
                    restoreNames = function (text) {
                        if (text.indexOf(paragraph_mark) < 0) return text;
                        text = text.replace(ownName, function (all, codes) { return writtenName(codes) || anchorNames[all] || all; });
                        return unshield(unmasked(text.replace(ownTag, function (all, codes) { return writtenTag(codes) || all; })));
                    };
                    // White space in markup can be a character reference, such as "&#32;" (markupWhiteSpace).
                    // So can the white space beside an element that shows nothing. The two tests read only
                    // the end or the start of a text.
                    var spaceOrReference = '(?:[ \\t\\r\\n]|&#0*(?:9|10|13|32)(?![0-9]);?|&#[xX]0*(?:9|[aAdD]|20)(?![0-9a-fA-F]);?|&Tab;|&NewLine;)';
                    var startsWithSpace = new RegExp('^' + spaceOrReference), spaceReference = new RegExp('^' + spaceOrReference + '$'), everySpace = new RegExp(spaceOrReference, 'g');
                    var endsWithSpace = function (text) {
                        var reference = text.lastIndexOf('&');
                        return /[ \t\r\n]$/.test(text) || (reference >= 0 && spaceReference.test(text.slice(reference)));
                    };
                    // At millions of characters, the pattern of a group (markupWhiteSpace) stops with an error. So
                    // this test takes them one by one.
                    var showsText = function (text) {
                        var first = /[^ \t\r\n]/.exec(text);
                        return !!first && (first[0] !== '&' || text.slice(first.index).replace(everySpace, '') !== '');
                    };
                    // The new names, the masks and the other texts of this editor in the markup.
                    // - A true value of "spaces" also gives the comments before and after white space,
                    //   and the texts in the place of white space. The value "texts" gives no comment.
                    // - A true value of "plain" gives no text in the place of white space.
                    // - "sides" is for an insert and a paste (sidesOfCaret).
                    // The function reads a start tag as the HTML parser of a browser reads it. A tag
                    // gets its new names only when TinyMCE reads it with the same end (sameTag).
                    carryNames = function (markup, special, spaces, plain, sides) {
                        var text = String(markup), out = '', from = 0, match, end, ended = null, e;
                        // The place of the first comment start with no end (breaksWithNotes, above).
                        var comments = spaces === true, openComment = -1;
                        // The number of open pre and code elements, for the comments before a block.
                        var depth = 0;
                        // The namespace of each element (namespaces, above). In an svg or math
                        // element, a "/" before the end of a start tag ends the element, also
                        // for a browser.
                        var tracker = namespaces(foreignName.test(text) || !!(sides && sides.context)), voidElements = editor.schema.getShortEndedElements();
                        // For an insert, the list starts with the elements around the caret. So a "/" also ends
                        // an element of svg in markup that goes in at a caret in an svg element.
                        if (sides && sides.context) {
                            tinymce.each(sides.context, function (tag) {
                                var name = lowerCase(/^<([^ >]+)/.exec(tag)[1]);
                                tracker.open(name, tracker.of(name, tag), tag);
                            });
                            tracker.keep();
                        }
                        // The markup of an insert or a paste goes into the element at the caret. In an element of
                        // svg or MathML there, a browser reads a CDATA section as text. So for such a caret, a
                        // second list of namespaces starts with the elements around it (sides.context). That list
                        // tells where a browser reads a section as a comment.
                        var around = null;
                        if (comments && sides && sides.context) {
                            around = namespaces(true);
                            tinymce.each(sides.context, function (tag) {
                                var name = lowerCase(/^<([^ >]+)/.exec(tag)[1]);
                                around.open(name, around.of(name, tag), tag);
                            });
                            around.keep();
                        }
                        // The white-space elements of the schema, and the number of them that are
                        // open. An outer one starts a group of white-space texts, and the group
                        // counts when the element holds an inner one (shield).
                        var whiteSpace = spaces && !plain ? editor.schema.getWhiteSpaceElements() : null;
                        var open = 0, region = null;
                        // The names of the elements that TinyMCE keeps open.
                        // - A browser ends an open heading at a heading end tag of each level, so
                        //   </h4> ends an h3 element. TinyMCE ends an element only at an end tag
                        //   with its own name, and each later block then went into the heading.
                        //   So such an end tag gets the name of the open heading.
                        // - A browser ignores such an end tag when an element of headingScope is
                        //   open in the heading, such as a table cell. The end tag then stays as
                        //   it is. The lists headingAt and scopeAt hold the places of the open
                        //   headings and of those open elements in "tags".
                        // - Past maxOpenElements open elements, a start tag with a "/" before its
                        //   end keeps the rule of TinyMCE (openTags, above).
                        var opened = openElements(), tags = opened.names, headingName = /^h[1-6]$/;
                        var headingScope = /^(applet|caption|html|table|td|th|marquee|object|template|mi|mo|mn|ms|mtext|annotation-xml|foreignobject|desc|title)$/;
                        var headingAt = [], scopeAt = [];
                        // An element of "tags" ends. The counts of the open pre and code elements
                        // and of the open white-space elements follow the list. So an end tag
                        // with no open element of its name changes no count.
                        var closeTag = function (name, index) {
                            if (headingAt[headingAt.length - 1] === index) headingAt.pop();
                            if (scopeAt[scopeAt.length - 1] === index) scopeAt.pop();
                            if (depth > 0 && (name === 'pre' || name === 'code')) depth--;
                            if (open > 0 && hasOwn(whiteSpace, name) && !hasOwn(special, name)) open--;
                        };
                        // The place after the last tag, the edits of the tags and the texts of
                        // the groups that count.
                        var gapFrom = 0, tagEdits = [], kept = [];
                        // White space beside an element that shows nothing can be content
                        // (showsNoContent). It is content when a text or the tag of an inline element
                        // stands at its other side. Such elements can stand side by side, also with a
                        // comment between them. So the walk reads through each of them.
                        // - inlineBefore is true when a text or the tag of an inline element stands
                        //   before the place of the walk. Only such elements, comments and white
                        //   space can stand between the two.
                        // - afterRun holds an edit for each place directly after such an element
                        //   where white space follows. The edit puts the comment of spaceMark
                        //   there when a text or the tag of an inline element follows.
                        // - spaceKept is true when white space before such an element got that comment.
                        // - A true value of spaceBeforeCaret stands for white space of the document before the
                        //   caret.
                        // - TinyMCE removes an element of some kinds with no attribute and no content,
                        //   such as <b></b>. So the walk reads through it too. "emptied" is the name of
                        //   such an element up to its end tag. "noSpaceYet" is true after an element
                        //   that shows nothing, up to the next white space or content.
                        var inlineBefore = !!sides && sides.before, afterRun = [], spaceCarried = false, spaceKept = false, spaceBeforeCaret = !!sides && sides.spaced;
                        var emptied = '', noSpaceYet = false;
                        var endRun = function (content) {
                            for (var r = 0; content && r < afterRun.length; r++) afterRun[r][2] = spaceComment;
                            afterRun = [];
                            spaceKept = noSpaceYet = spaceBeforeCaret = false;
                        };
                        var spaceFollows = function (place) {
                            noSpaceYet = !startsWithSpace.test(startOfText(text, place));
                            if (noSpaceYet) return;
                            var afterElement = [place, place, ''];
                            tagEdits.push(afterElement);
                            afterRun.push(afterElement);
                        };
                        var readGap = function (to) {
                            if (!region || gapFrom >= to) return;
                            var gap = text.slice(gapFrom, to), run;
                            // A gap is markup, so a group holds each reference to such a character.
                            markupWhiteSpace.lastIndex = 0;
                            while ((run = markupWhiteSpace.exec(gap))) {
                                region.runs.push([gapFrom + run.index, gapFrom + run.index + run[0].length, shield(run[0])]);
                            }
                        };
                        var endRegion = function () {
                            for (var r = 0; region.inner && r < region.runs.length; r++) kept.push(region.runs[r]);
                            region = null;
                        };
                        // The place of the next "data-mce-type" text. The search goes through
                        // the markup one time.
                        var typeAt = text.indexOf(typeText);
                        // The tokens of TinyMCE that can hold a "<" in their text: a comment, a CDATA
                        // section, a doctype and a processing instruction. Then a start tag. Each
                        // other "<" is text, or the start of an end tag. An end tag counts for
                        // the number of open elements, and no white space of it is text.
                        var tagStart = /<(?:(!--)|(!\[CDATA\[)|(!DOCTYPE)|(\?[^\s\/<>])|([A-Za-z][^\t\n\f\r \/>]*)|(\/[A-Za-z][^\t\n\f\r \/>]*(?=[\t\n\f\r \/>])))/g;
                        var tokenEnds = [null, /--!?>/g, /\]\]>/g, />/g, /[?\/]>/g];
                        var space = /[\t\n\f\r ]/, nameEnd = /[\t\n\f\r \/>=]/;
                        // The second alternative of sameTag takes one character. So a start tag
                        // that the pattern does not match starts no search in the rest of the text.
                        // Such a search took very long for many such tags.
                        var sameTag = /(<[A-Za-z][A-Za-z0-9\-_\:\.]*(?:(?:\s+[^"'>]+(?:(?:"[^"]*")|(?:'[^']*')|[^>]*))*|\/|\s+)>)|[\s\S]/g;
                        special = special || editor.schema.getSpecialElements();
                        // True for a place in one of the ranges. The ranges are in the sequence of the
                        // text, so each step of the search takes half of them. A read of each range
                        // took very long for a tag with thousands of data-mce-type attributes.
                        var within = function (ranges, place) {
                            var low = 0, high = ranges.length;
                            while (low < high) {
                                var middle = (low + high) >> 1;
                                if (ranges[middle][1] <= place) low = middle + 1; else high = middle;
                            }
                            return low < ranges.length && place >= ranges[low][0];
                        };
                        while ((match = tagStart.exec(text))) {
                            var at = tagStart.lastIndex, kind = 1;
                            tracker.between(text, gapFrom, match.index);
                            if (around) around.between(text, gapFrom, match.index);
                            readGap(match.index);
                            // True for white space directly before this token. TinyMCE ignores an end
                            // tag with no open element of its name. So white space before such a tag
                            // is directly before the next token too.
                            var spaceHere = match.index > gapFrom ? endsWithSpace(text.slice(gapFrom, match.index)) : match.index === gapFrom && spaceCarried;
                            spaceCarried = false;
                            // A text before this token.
                            if (comments && showsText(text.slice(gapFrom, match.index))) {
                                inlineBefore = true;
                                endRun(true);
                            }
                            while (kind < 5 && !match[kind]) kind++;
                            if (kind < 5) {
                                // TinyMCE reads the markup with a ">" after it. So a token that
                                // lacks only its last ">" is a token, and each other token with
                                // no end is text.
                                if (ended === null) ended = text + '>';
                                tokenEnds[kind].lastIndex = at;
                                tagStart.lastIndex = tokenEnds[kind].exec(ended) ? Math.min(tokenEnds[kind].lastIndex, text.length) : at;
                                if (kind === 1 && tagStart.lastIndex === at && openComment < 0) openComment = match.index;
                                // In an svg or math element, a browser reads the characters of a CDATA section as text.
                                if (kind === 2 && tracker.current() !== 'html') tracker.between(text, at, tagStart.lastIndex - 3);
                                if (around && kind === 2 && around.current() !== 'html') around.between(text, at, tagStart.lastIndex - 3);
                                // A comment that a browser reads as a comment gets the mark of commentMark.
                                // A section in an element of HTML with no ">" in its text becomes such a comment.
                                // After a comment start with no end, the loop below drops each edit that starts a
                                // comment. A section there got only the end of its comment, which ended the open
                                // comment of the author. So such a section stays as it is.
                                var tokenEnd = tagStart.lastIndex;
                                if (comments && kind === 1 && tokenEnd > at && text.substr(at, 7) === '[CDATA[') {
                                    tagEdits.push([at, at, commentMark]);
                                } else if (comments && kind === 2 && openComment < 0 && (around || tracker).current() === 'html' && text.substr(tokenEnd - 3, 3) === ']]>' && text.slice(at, tokenEnd - 3).indexOf('>') < 0) {
                                    tagEdits.push([match.index, at, '<!--' + commentMark + sectionOrigin + '[CDATA[']);
                                    tagEdits.push([tokenEnd - 1, tokenEnd - 1, '--']);
                                }
                                gapFrom = tagStart.lastIndex;
                                continue;
                            }
                            if (match[6]) {
                                var closed = lowerCase(match[6].slice(1)), closedAt = text.indexOf('>', at);
                                if (shorterName.test(match[6].slice(1))) tagEdits.push([match.index + 2, at, carriedTag(lowerCase(match[6].slice(1)))]);
                                gapFrom = closedAt < 0 ? text.length : closedAt + 1;
                                tracker.end(closed);
                                if (around) around.end(closed);
                                // TinyMCE reads an end tag only with a ">" directly after its name.
                                var endAt = text.charAt(at) === '>' ? opened.find(closed) : -1;
                                var nearHeading = headingAt.length ? headingAt[headingAt.length - 1] : -1;
                                if (endAt < 0 && text.charAt(at) === '>' && headingName.test(closed) &&
                                    nearHeading > (scopeAt.length ? scopeAt[scopeAt.length - 1] : -1)) {
                                    endAt = nearHeading;
                                    tagEdits.push([match.index + 2, at, tags[endAt]]);
                                }
                                // TinyMCE also ignores an end tag with no open element of its name.
                                if (comments && (closed === emptied || (endAt < 0 && text.charAt(at) === '>' && closed !== 'br'))) {
                                    spaceCarried = spaceHere;
                                    if (noSpaceYet && !spaceHere) spaceFollows(gapFrom);
                                } else if (comments) {
                                    inlineBefore = !tinymceBlock(closed);
                                    endRun(inlineBefore);
                                }
                                emptied = '';
                                if (endAt < 0) spaceCarried = spaceHere;
                                if (endAt >= 0) {
                                    var openBefore = open;
                                    opened.popTo(endAt, closeTag);
                                    // The outer white-space element ended.
                                    if (open < openBefore && open === 0) endRegion();
                                }
                                continue;
                            }
                            if (!match[5]) continue;
                            // The element name that TinyMCE gets, and the place after the name.
                            var otherName = shorterName.test(match[5]), tagName = otherName ? carriedTag(lowerCase(match[5])) : match[5], tagNameEnd = at;
                            if (otherName) tagEdits.push([match.index + 1, at, tagName]);
                            var names = [], values = [], bare = [], holdsEnd = false, ofTinymce = false;
                            // Each attribute with the name data-mce-type: its start, its end and its value.
                            var types = [];
                            // True for a br element with an attribute of the content (breakComment).
                            var lineBreak = comments && /^br$/i.test(match[5]), ofContent = false;
                            // A browser reads a "/" directly after the name of the element as white
                            // space, unless the tag ends there. TinyMCE reads such a tag as text.
                            var slashAt = text.charAt(at) === '/' && text.charAt(at + 1) !== '>' ? at : -1;
                            // The place after the element name or after the last attribute (tailFrom).
                            // The editor removes the data-mce-type attributes (below), and a "/" before
                            // them can then be the last character of the tag. So keptEnd is that place
                            // without the data-mce-type attributes at the end of the tag.
                            var tailFrom = at, keptEnd = at;
                            for (;;) {
                                tailFrom = at;
                                while (at < text.length && (space.test(text.charAt(at)) || text.charAt(at) === '/')) at++;
                                if (at >= text.length || text.charAt(at) === '>') break;
                                // The first character is in the name, also "=".
                                var start = at++;
                                while (at < text.length && !nameEnd.test(text.charAt(at))) at++;
                                var typeName = at - start === typeText.length && lowerCase(text.slice(start, at)) === typeText, nameAt = at;
                                if (!plainName.test(text.slice(start, at))) names.push([start, at]);
                                if (lineBreak && !/^data-mce-/i.test(text.slice(start, at))) ofContent = true;
                                while (at < text.length && space.test(text.charAt(at))) at++;
                                if (text.charAt(at) !== '=') {
                                    if (typeName) types.push([start, nameAt, '']);
                                    else keptEnd = nameAt;
                                    continue;
                                }
                                for (at++; at < text.length && space.test(text.charAt(at)); at++);
                                var quote = text.charAt(at), valueText = '';
                                if (quote === '"' || quote === "'") {
                                    end = text.indexOf(quote, at + 1);
                                    if (end >= 0) {
                                        values.push([at, end + 1]);
                                        valueText = text.slice(at + 1, end);
                                        var inside = text.indexOf('>', at + 1);
                                        if (inside >= 0 && inside < end) holdsEnd = true;
                                    }
                                    at = end < 0 ? text.length : end + 1;
                                } else {
                                    var valueStart = at;
                                    while (at < text.length && !space.test(text.charAt(at)) && text.charAt(at) !== '>') at++;
                                    bare.push([valueStart, at]);
                                    valueText = text.slice(valueStart, at);
                                }
                                if (typeName) types.push([start, at, valueText]);
                                else keptEnd = at;
                            }
                            // A browser reads the first of two attributes with one name.
                            if (types.length && ownType.test(types[0][2])) {
                                ofTinymce = true;
                                types = [];
                            }
                            // TinyMCE uses its pattern on the markup with a ">" after it, and reads
                            // a start tag with no end as text. On the markup alone, the pattern
                            // needed hours for a start tag with no end and many words.
                            // A quote in a value with no quotes can also give TinyMCE another end.
                            var agrees = false, edits = [], stray = false;
                            for (var b = 0; b < bare.length && !stray; b++) stray = /["']/.test(text.slice(bare[b][0], bare[b][1]));
                            if ((names.length || holdsEnd || stray || slashAt >= 0 || otherName) && at < text.length) {
                                sameTag.lastIndex = match.index;
                                // TinyMCE does not get an element with another name under the name of the
                                // author. So the test of the written tag (below) decides for it.
                                var same = otherName ? null : sameTag.exec(ended === null ? (ended = text + '>') : ended);
                                agrees = !!same && same[1] !== undefined && sameTag.lastIndex === at + 1;
                                var agreed = agrees;
                                if (holdsEnd && !otherName && (!agrees || names.length)) {
                                    // The tag goes to TinyMCE with no white-space character before
                                    // its end, and with a space after each quoted value that
                                    // another character follows (above).
                                    var tag = '', outside = '', read = match.index;
                                    for (var v = 0; v < values.length; v++) {
                                        var after = values[v][1], next = text.charAt(after);
                                        outside += text.slice(read, values[v][0]);
                                        tag += text.slice(read, after);
                                        read = after;
                                        if (after === at) continue;
                                        if (!space.test(next)) {
                                            edits.push([after, after, ' ']);
                                            tag += ' ';
                                        } else if (after + 1 === at) {
                                            edits.push([after, after + 1, '']);
                                            read = after + 1;
                                        }
                                    }
                                    outside += text.slice(read, at);
                                    tag += text.slice(read, at + 1);
                                    // A quote outside a value can start a value for TinyMCE that ends
                                    // after the tag. Such a tag gets the references below.
                                    var repairs = edits.length;
                                    sameTag.lastIndex = 0;
                                    same = !/["']/.test(outside) && edits.length && sameTag.exec(tag);
                                    agrees = !!same && same[1] !== undefined && same[0].length === tag.length;
                                    // A tag that needs no change keeps the answer of the first test.
                                    if (!agrees) { edits = []; if (!repairs) agrees = agreed; }
                                }
                                // A quote outside a quoted value can start a value for TinyMCE,
                                // which then reads the tag with another end. So each ">" of a quoted
                                // value and each quote of a value with no quotes becomes a character
                                // reference. The tag then holds a ">" only at its end and a quote
                                // only around a value, and a browser reads the same attributes.
                                // Two other kinds of tag get that form too:
                                // - A tag with a data-mce-type attribute. The editor removes that
                                //   attribute (below), and the tag can then have only one
                                //   white-space character before its end.
                                // - A tag with a quote in a value with no quotes. A quote in a name
                                //   can pair with that quote for TinyMCE.
                                if (!agrees || stray || (types.length && holdsEnd && at < text.length)) {
                                    var escapes = slashAt >= 0 ? [[slashAt, slashAt + 1, ' ']] : [], c, k;
                                    for (k = 0; k < values.length; k++) {
                                        for (c = text.indexOf('>', values[k][0]); c >= 0 && c < values[k][1]; c = text.indexOf('>', c + 1)) escapes.push([c, c + 1, '&gt;']);
                                    }
                                    for (k = 0; k < bare.length; k++) {
                                        for (c = bare[k][0]; c < bare[k][1]; c++) {
                                            if (text.charAt(c) === '"') escapes.push([c, c + 1, '&quot;']);
                                            else if (text.charAt(c) === "'") escapes.push([c, c + 1, '&#39;']);
                                        }
                                    }
                                    // A removed data-mce-type attribute needs no character reference.
                                    escapes = escapes.filter(function (escape) { return !within(types, escape[0]); });
                                    var changes = escapes.slice(), written = '<' + tagName, readAt = tagNameEnd;
                                    for (k = 0; k < types.length; k++) changes.push([types[k][0], types[k][1], '']);
                                    for (k = 0; k < names.length; k++) changes.push([names[k][0], names[k][1], carried(lowerCase(text.slice(names[k][0], names[k][1])))]);
                                    changes.sort(function (a, b) { return a[0] - b[0]; });
                                    for (k = 0; k < changes.length; k++) {
                                        written += text.slice(readAt, changes[k][0]) + changes[k][2];
                                        readAt = changes[k][1];
                                    }
                                    written += text.slice(readAt, at + 1);
                                    sameTag.lastIndex = 0;
                                    same = (changes.length || otherName) && sameTag.exec(written);
                                    if (same && same[1] !== undefined && same[0].length === written.length) {
                                        agrees = true;
                                        edits = escapes;
                                    }
                                }
                            }
                            // A browser ends a value with no quotes only at a white-space character
                            // of HTML. TinyMCE also ends it at each other white-space character, such
                            // as U+00A0. So such a character becomes a character reference. A removed
                            // data-mce-type attribute needs none: two edits of one place wrote the
                            // rest of the removed value again, as attributes.
                            for (var bb = 0; at < text.length && bb < bare.length; bb++) {
                                for (var cc = bare[bb][0]; cc < bare[bb][1]; cc++) {
                                    if (/[^\S\t\n\f\r ]/.test(text.charAt(cc)) && !within(types, cc)) edits.push([cc, cc + 1, '&#' + text.charCodeAt(cc) + ';']);
                                }
                            }
                            for (var n = 0; agrees && n < names.length; n++) {
                                edits.push([names[n][0], names[n][1], carried(lowerCase(text.slice(names[n][0], names[n][1])))]);
                            }
                            // The mask for each "data-mce-type" text of the attributes, but not in a
                            // name that gets a new name.
                            while (typeAt >= 0 && typeAt < match.index) typeAt = text.indexOf(typeText, typeAt + 1);
                            for (n = 0; at < text.length && n < types.length; n++) edits.push([types[n][0], types[n][1], '']);
                            for (; typeAt >= 0 && typeAt < at; typeAt = text.indexOf(typeText, typeAt + typeText.length)) {
                                var inName = typeAt < tagNameEnd || (agrees && within(names, typeAt)) || within(types, typeAt);
                                if (!ofTinymce && !inName && at < text.length) edits.push([typeAt, typeAt + typeText.length, typeMask]);
                            }
                            // The comment before a block in a pre or code element (spaceMark).
                            var element = lowerCase(match[5]);
                            // A browser ignores a "/" before the end of the start tag of an HTML
                            // element that can have content. TinyMCE reads the first "/" of the
                            // attributes as the end of the element when it is their last character.
                            // So a space takes the place of each "/" after the last attribute. When
                            // the "/" is the end of a value with no quotes, a space goes after that
                            // value.
                            // - An HTML element in an svg or math element gets the same rule, such
                            //   as a div element in a foreignObject element (namespaces).
                            var isVoid = hasOwn(voidElements, element), isRaw = hasOwn(special, element);
                            var ns = tracker.of(element, text.slice(match.index, at + 1));
                            var nsAround = around ? around.of(element, text.slice(match.index, at + 1)) : null;
                            if (types.length) tailFrom = Math.max(keptEnd, slashAt + 1);
                            var inValue = at < text.length && bare.length > 0 && bare[bare.length - 1][1] === at && text.charAt(at - 1) === '/' && !within(types, at - 1);
                            var closing = inValue;
                            for (var tail = tailFrom; !closing && tail < at && at < text.length; tail++) closing = text.charAt(tail) === '/' && !within(types, tail);
                            // For a browser, a "/" directly before the end of the tag ends an SVG
                            // or a MathML element. A "/" in a value does not.
                            var slashEnd = !inValue && at < text.length && text.charAt(at - 1) === '/';
                            var keepsOpen = ns === 'html' && !isVoid && !isRaw;
                            // TinyMCE then reads the element with no content.
                            var pastLimit = closing && keepsOpen && tags.length >= maxOpenElements;
                            if (closing && keepsOpen && !pastLimit) {
                                if (inValue) edits.push([at, at, ' ']);
                                for (var t = tailFrom; !inValue && t < at; t++) {
                                    if (text.charAt(t) === '/' && t !== slashAt && !within(types, t)) edits.push([t, t + 1, ' ']);
                                }
                            }
                            // A browser ends an SVG or a MathML element at that "/". TinyMCE can read
                            // the tag in another way. In the first two cases, the tag gets a space in
                            // the place of its last "/", and an end tag after it.
                            // - Some elements have raw text for TinyMCE, such as title and style. So
                            //   <title/> in an svg element took the rest of the markup as its text.
                            // - With another "/" in the tag, TinyMCE read no end, and put the next
                            //   elements into that element. An example is <use href="/icons.svg#a"/>.
                            // - A "/" at the end of a value with no quotes is an end only for TinyMCE.
                            //   A space then goes after that value.
                            var rawEnd = ns !== 'html' && isRaw && slashEnd;
                            if (rawEnd) edits.push([at - 1, at, ' '], [at + 1, at + 1, '</' + tagName + '>']);
                            if (ns !== 'html' && !isVoid && !isRaw) {
                                if (inValue) edits.push([at, at, ' ']);
                                else if (slashEnd && text.indexOf('/', match.index) < at - 1) edits.push([at - 1, at, ' '], [at + 1, at + 1, '</' + tagName + '>']);
                            }
                            // An element that a browser reads with no content.
                            var staysEmpty = isVoid || (ns !== 'html' && slashEnd) || pastLimit;
                            if (around && !isRaw && at < text.length && !(nsAround === 'html' ? isVoid : slashEnd)) around.open(element, nsAround, text.slice(match.index, at + 1));
                            if (!staysEmpty && !isRaw && at < text.length) {
                                tracker.open(element, ns, text.slice(match.index, at + 1));
                                opened.push(element, closeTag);
                                if (headingName.test(element)) headingAt.push(tags.length - 1);
                                if (headingScope.test(element)) scopeAt.push(tags.length - 1);
                            }
                            if (comments && at < text.length) {
                                var spaceBefore = spaceHere;
                                var hidden = showsNoContent.test(element);
                                // TinyMCE moves a param element out of an inline element, and removes the white
                                // space before it.
                                if (element === 'param' && sides && sides.inline) spaceBeforeCaret = false;
                                if (spaceBefore && ((depth > 0 && tinymceBlock(element)) || (hidden && inlineBefore))) {
                                    edits.push([match.index, match.index, spaceComment]);
                                    spaceKept = spaceKept || element !== 'param';
                                }
                                var rule = !hidden && !/\S/.test(text.slice(tagNameEnd, at)) && editor.schema.getElementRule(element);
                                var closeAt = rule && rule.removeEmpty && !tinymceBlock(element) ? text.indexOf('<', at) : -1;
                                if (closeAt >= 0 && text.substr(closeAt, element.length + 3).toLowerCase() === '</' + element + '>' && !showsText(text.slice(at + 1, closeAt))) {
                                    emptied = element;
                                    spaceCarried = spaceBefore;
                                }
                                // Each other tag ends a run of elements that show nothing.
                                if (!hidden && !emptied) {
                                    // A br element ends a line, and a page shows no white space there.
                                    inlineBefore = element !== 'br' && !tinymceBlock(element);
                                    endRun(inlineBefore);
                                }
                                if ((element === 'pre' || element === 'code') && !staysEmpty) depth++;
                            }
                            // An element with raw text starts and ends here (shield).
                            if (whiteSpace && at < text.length && hasOwn(whiteSpace, element)) {
                                if (hasOwn(special, element)) {
                                    if (region) region.inner = true;
                                } else if (!staysEmpty) {
                                    // An inner element counts from its start tag: TinyMCE ends it
                                    // at the end of the outer one at the latest.
                                    if (!open) region = { runs: [], inner: false };
                                    else region.inner = true;
                                    open++;
                                }
                            }
                            // The comment after a br element with an attribute (breakComment).
                            if (lineBreak && ofContent && at < text.length) {
                                var next = at + 1;
                                while (next < text.length && space.test(text.charAt(next))) next++;
                                var follows = /^<([A-Za-z][A-Za-z0-9]*)/.exec(text.substr(next, 16));
                                if (next >= text.length || text.substr(next, 2) === '</' || (follows && closesParagraph.test(follows[1].toLowerCase()))) {
                                    edits.push([at + 1, at + 1, '<!--' + breakComment + '-->']);
                                }
                            }
                            edits.sort(function (a, b) { return a[0] - b[0] || a[1] - b[1]; });
                            for (e = 0; e < edits.length; e++) tagEdits.push(edits[e]);
                            at = Math.min(at + 1, text.length);
                            // The raw text of the element, to its end tag. TinyMCE has an end
                            // pattern for each such element.
                            var raw = match[5].toLowerCase();
                            if (!rawEnd && Object.prototype.hasOwnProperty.call(special, raw)) {
                                special[raw].lastIndex = at;
                                var close = special[raw].exec(text);
                                at = close ? close.index + close[0].length : text.length;
                            }
                            // White space directly after an element that shows nothing: the tokens
                            // after it decide (endRun).
                            if (comments && showsNoContent.test(element) && (isVoid || isRaw)) spaceFollows(at);
                            tagStart.lastIndex = gapFrom = at;
                        }
                        // TinyMCE ends an element with no end tag at the end of the markup.
                        readGap(text.length);
                        if (region) endRegion();
                        // After the end of a paste, the text after the caret follows. TinyMCE makes a non-breaking
                        // space of the last space there. With another space in that gap, a page showed two
                        // spaces, so the last one goes.
                        // - For an insert, TinyMCE makes that character before this function reads the markup.
                        //   So there it stays.
                        // - An element such as code keeps each space of a paste.
                        if (comments) {
                            if (!showsText(text.slice(gapFrom)) && !(sides && sides.keeps)) {
                                if (!sides || !sides.after || !inlineBefore) afterRun = [];
                                else if ((spaceKept || spaceBeforeCaret) && afterRun.length && (spaceCarried || afterRun[afterRun.length - 1][0] === gapFrom)) afterRun.pop();
                            }
                            endRun(true);
                        }
                        // The edits of the tags and the texts of the groups, in the sequence of
                        // the markup.
                        for (var t = 0, g = 0; t < tagEdits.length || g < kept.length;) {
                            var first = g >= kept.length || (t < tagEdits.length && (tagEdits[t][0] - kept[g][0] || tagEdits[t][1] - kept[g][1]) <= 0);
                            var step = first ? tagEdits[t++] : kept[g++];
                            // Two edits of one place write the text after it two times, and TinyMCE can read
                            // attributes in the second copy. So the second edit goes.
                            if (step[0] < from || (openComment >= 0 && step[0] > openComment && step[2].indexOf('<!--') === 0)) continue;
                            out += text.slice(from, step[0]) + step[2];
                            from = step[1];
                        }
                        return from ? out + text.slice(from) : text;
                    };
                    var restoreTree = function (root) {
                        for (var node = root.firstChild; node; node = node.walk()) {
                            if (typeof node.value === 'string') node.value = restoreNames(node.value);
                            var ownElement = node.type === 1 && ownWholeTag.exec(node.name);
                            if (ownElement && writtenTag(ownElement[1])) node.name = writtenTag(ownElement[1]);
                            for (var i = 0; node.attributes && i < node.attributes.length; i++) {
                                var attribute = node.attributes[i], own = ownWholeName.exec(attribute.name);
                                var name = unmasked((own && (writtenName(own[1]) || anchorNames[attribute.name])) || attribute.name);
                                var value = typeof attribute.value === 'string' ? restoreNames(attribute.value) : attribute.value;
                                if (name === attribute.name && value === attribute.value) continue;
                                delete node.attributes.map[attribute.name];
                                attribute.name = name;
                                node.attributes.map[name] = attribute.value = value;
                            }
                        }
                    };
                    // A plugin adds an attribute filter of the parser or of the serializer by the
                    // name of the attribute in the document. Such a filter runs while the attribute
                    // has its new name. So a filter for a name that the parser of TinyMCE cannot
                    // read is added under the new name. It gets that name as its name argument.
                    var filtersByNewName = function (owner) {
                        var add = owner.addAttributeFilter;
                        owner.addAttributeFilter = function (names, callback) {
                            var list = [].concat(tinymce.explode(names) || []);
                            for (var i = 0; i < list.length; i++) if (!plainName.test(list[i])) list[i] = carried(lowerCase(list[i]));
                            return add.call(this, list, callback);
                        };
                    };
                    filtersByNewName(editor.parser);
                    filtersByNewName(editor.serializer);
                    // The media plugin shows a video, audio, iframe or object element as a
                    // placeholder: an img element, or a span element for an iframe. A browser moves
                    // an img or a span element out of an svg or math element, so the editor moved
                    // such a media element out. There, a browser reads the element as an SVG or a
                    // MathML element, which is no media element. So a node filter of another script
                    // for one of those four names does not get such an element. The element stays
                    // in its place.
                    // - The first-attribute filter of this setup still gets each element.
                    // - A part of an svg or math element can hold HTML, such as foreignObject. A
                    //   media element there is a media element, and gets its placeholder.
                    // - A browser moves an element with one of the breaksOut names out of an svg or
                    //   math element. So the content of such an element is HTML.
                    // - TinyMCE has a node filter that makes a span element of a font element. That
                    //   filter does not get an SVG or a MathML font element either.
                    var mediaNames = /^(video|audio|iframe|object)$/;
                    var onlyHtml = function (filter) {
                        return function (nodes, name, args) {
                            if (!mediaNames.test(name) && name !== 'font') return filter.apply(this, arguments);
                            var html = [];
                            for (var i = 0; i < nodes.length; i++) if (!notHtml(nodes[i])) html.push(nodes[i]);
                            if (html.length) filter.call(this, html, name, args);
                        };
                    };
                    // A plugin adds its node filters before or after this setup. An old TinyMCE 4,
                    // such as 4.7.4, cannot give the filters that it has.
                    for (f = 0; f < nodeFilters.length; f++) {
                        if (!mediaNames.test(nodeFilters[f].name) && nodeFilters[f].name !== 'font') continue;
                        for (w = 0; w < nodeFilters[f].callbacks.length; w++) {
                            if (nodeFilters[f].callbacks[w] !== keepFirstOfEach) nodeFilters[f].callbacks[w] = onlyHtml(nodeFilters[f].callbacks[w]);
                        }
                    }
                    // This filter removes an empty style attribute of a font element.
                    // - A browser ends an svg element before a div element in it. So a font element after that
                    //   div element is an HTML element, and the serializer makes a span element of it.
                    // - The tree of TinyMCE still has that font element in the svg element. TinyMCE then
                    //   writes an empty style attribute, and the second save gave other markup.
                    editor.serializer.addNodeFilter('font', function (nodes) {
                        for (var i = 0; i < nodes.length; i++) if (nodes[i].attr('style') === '') nodes[i].attr('style', null);
                    });
                    var addNodeFilter = editor.parser.addNodeFilter;
                    editor.parser.addNodeFilter = function (names, callback) {
                        return addNodeFilter.call(this, names, callback === keepFirstOfEach ? callback : onlyHtml(callback));
                    };
                    // TinyMCE parses an insert two times when the caret element cannot hold it. It
                    // parses the markup, and then the top block of the caret with that markup. The
                    // rules are the same for the two. A block in an inline element must not go into
                    // a p element. So the editor then tells TinyMCE that the caret element cannot
                    // hold the insert. The filter above makes a div element of the p element.
                    var insert = null, parseAsTinymce = editor.parser.parse, serializeAsTinymce = editor.serializer.serialize;
                    // TinyMCE reads markup with missing or wrong end tags in another way than a browser.
                    // A browser opens an i element with no end tag again in each later paragraph, and
                    // TinyMCE ends it with its paragraph. The editor then showed and stored other content
                    // than the page showed. So a browser document reads the markup first, and TinyMCE
                    // gets the markup that this document writes.
                    // - TinyMCE gets the markup of the author as written when it reads the same elements
                    //   in the two, with text in the same places. Else it gets the reading of the browser
                    //   for the whole markup. A browser drops or changes some parts, such as a CDATA
                    //   section (intended).
                    // - The document is inert: it has no window, runs no script and loads no file.
                    // The tags of the elements that the parser of TinyMCE reads, in their sequence. A "#" stands
                    // for each place between two tags that holds text.
                    // - A browser moves text out of a table element, and then the tags alone can be the same.
                    //   White space alone is no text here, because TinyMCE adds and removes it.
                    // - In an svg or math element, a browser reads a CDATA section as text. In HTML, it makes a
                    //   comment of the section.
                    // - When a p or li element has no end tag, that parser first puts the next one into it, and
                    //   moves it out later. So the next start tag does not end these two elements here.
                    // - The parser stops with an error for some markup, such as a tag with the name
                    //   "constructor". The result is then null.
                    // - Markup can go in at a caret in an element of svg or MathML. The list of namespaces then
                    //   starts with the elements around the caret (caretContext). A section is then text there too.
                    var tagsForTinymce = function (markup) {
                        var tags = [], spaces = namespaces(foreignName.test(markup) || !!caretContext);
                        opensAround(spaces);
                        var endedByNext = tinymce.extend({}, editor.schema.getSelfClosingElements());
                        var text = function (value) {
                            if (/[^\t\n\f\r ]/.test(value) && tags[tags.length - 1] !== '#') tags.push('#');
                        };
                        delete endedByNext.p;
                        delete endedByNext.li;
                        try {
                            new tinymce.html.SaxParser({
                                validate: false, allow_conditional_comments: true, self_closing_elements: endedByNext,
                                start: function (name, attributes, empty) {
                                    tags.push('<' + name);
                                    // The object also reads a start tag that opens no element, such as col.
                                    // The start tag of a formatting element, with the attributes as TinyMCE read them. The
                                    // object compares two such elements by their attributes.
                                    var space = spaces.of(name, ''), tag = '';
                                    for (var a = 0; !empty && formatting.test(name) && a < attributes.length; a++) {
                                        tag += ' ' + attributes[a].name + '="' + writtenAgain(attributes[a].value) + '"';
                                    }
                                    if (!empty) spaces.open(name, space, tag && '<' + name + tag + '>');
                                },
                                end: function (name) { tags.push('>' + name); spaces.end(name); },
                                // TinyMCE gives the text of an element such as style with a true second value.
                                text: function (value, raw) {
                                    if (!raw) spaces.between(value, 0, value.length);
                                    text(value);
                                },
                                cdata: function (value) {
                                    if (spaces.current() === 'html') return;
                                    spaces.between(value, 0, value.length);
                                    text(value);
                                }
                            }, editor.schema).parse(markup);
                        } catch (error) { return null; }
                        return tags.join(' ');
                    };
                    // The markup without a tag or a comment that has no end at the end of the markup. A quoted
                    // value of that tag can hold a ">". So the search reads the tokens as a browser reads them
                    // (browserTokens). A token that needs the ">" that the search adds has no end. TinyMCE ends a
                    // value with a first quote and no second one at the first ">". So the search reads such a value
                    // as a value with no quotes (asTinymce).
                    var withoutOpenTag = function (markup) {
                        var source = markup + '>', tokens = browserTokens(true), token;
                        while ((token = tokens.exec(source))) {
                            if (token[1]) tokens.lastIndex = afterToken(source, token, false);
                            if (tokens.lastIndex > markup.length) return markup.slice(0, token.index);
                        }
                        return markup;
                    };
                    // The elements of a result of tagsForTinymce, without the places that hold text.
                    var tagsWithNoText = function (tags) { return tags && tags.replace(/ ?#/g, ''); };
                    // True when a browser keeps more than 10,000 elements open at one place in the markup. In a
                    // document with no window, the time of the parser of Chrome grows with the square of that
                    // number. 10,000 open elements take 0.5 seconds, and 20,000 take 2 seconds. TinyMCE then
                    // reads the markup alone.
                    // The count follows the rules of the HTML parser of Chrome 159 for its open elements (design D7).
                    // The comment of each rule is at the code of that rule.
                    // The count reads the markup that the inert document reads. That document reads the content
                    // of a noscript element as markup, and withoutNoscript puts an empty noembed element in the
                    // place of that element.
                    // The result is true in these cases too:
                    // - With many different formatting elements to open again, the time of a browser grows with
                    //   the square of their number at each block. 200 paragraphs that each leave a b element of
                    //   another class open take 0.2 seconds, 400 take 3 seconds and 800 take 60 seconds. So the
                    //   count adds that square at each tag and at each block, and stops when the sum passes
                    //   10,000,000, about 0.5 seconds.
                    // - The count needs a long search through its open elements.
                    // - The parser of the inert document searches its open elements at each token. So its time
                    //   grows with the open elements at each token too. 50,000 empty p elements after 9,000 open
                    //   elements take 7 seconds, against 0.2 seconds in a page. The count adds the open
                    //   elements at each tag, and two times when text comes before the tag. It stops when the
                    //   sum passes 100,000,000, about one second. 9,000 i elements with no end tag and with text
                    //   give 81,000,000.
                    var mostOpenElements = 10000, mostReopened = 10000000, mostSteps = 2000000, mostWork = 100000000;
                    // A browser opens no formatting element again before a start tag of these names.
                    var noReopen = new RegExp('^(' + endsP + '|p|table|tbody|thead|tfoot|tr|td|th|caption|colgroup|col|hr|template|param|source|track|rb|rtc|rp|rt|base|basefont|bgsound|link|meta|frame|script|style|title|textarea|iframe|noembed|noframes|plaintext)$');
                    // In an element of these names, a browser opens no earlier formatting element again.
                    var markers = /^(applet|object|marquee|template|td|th|caption)$/;
                    var rawText = /^(script|style|textarea|title|xmp|iframe|noembed|noframes|plaintext)$/;
                    var headTags = /^(base|basefont|bgsound|link|meta|noframes|script|style|template|title)$/;
                    var opensTooMany = function (markup, part) {
                        var tokens = browserTokens(), source = markup + '>';
                        // open: the names of the open elements. kinds: the kind of each open element. 'context' is a
                        // table part or a template element, which decides how a browser reads the tag of a table part.
                        // 'foreign' is an SVG or a MathML element, and each other element has ''.
                        // contexts: the names of the 'context' elements. bodies: for each of them, true for a
                        // template element with a start tag in it. spacesOf: the namespace of each open element.
                        // holds: 'html' or 'text' (mi and its like) for an SVG or a MathML element that can hold HTML.
                        // An annotation-xml element with another encoding has 'xml', and each other element has ''.
                        // actives: the formatting elements that a browser can open again, in the sequence of their
                        // start tags. A null entry is the start of a marker element. links: for each open element,
                        // its entry in that list. An entry with open false waits for the next text, and an entry
                        // with listed false is no longer in the list.
                        // foreign: the number of 'foreign' elements. maybe: the void tags that the count skipped as
                        // HTML while such an element was open. cells: true while a tag of a table part ends elements.
                        // - The inert document reads an insert and a paste in a template element (holderFor). So with
                        //   part, the count reads the markup as the content of a template element. That element is
                        //   the first of contexts, and it is no open element.
                        // - formSet: true from a form start tag to the next form end tag. A browser ignores each other
                        //   form start tag between the two, unless a template element is open.
                        var open = [], kinds = [], spacesOf = [], holds = [], links = [], actives = [];
                        var contexts = part ? ['template'] : [], bodies = part ? [false] : [], formSet = false, copied = false;
                        // named: the number of open elements of each name. A search for a name with none is not needed.
                        var steps = 0, rebuilt = 0, foreign = 0, maybe = 0, cells = false, token, named = Object.create(null);
                        var inTemplate = function () { return contexts.indexOf('template', part ? 1 : 0) >= 0; };
                        // groups: the entries of the list by name, for the start of the list and for each marker in it.
                        // Each holds the entries from that place to the next marker. For one name, count is the number
                        // of entries, and the first entry is alone in lone. From the second entry, keyed holds the entries
                        // by name and attributes, in the sequence of the list. So the count does not search the list for
                        // a start tag. It reads the attributes of a tag only from the second entry of a name.
                        var groups = [Object.create(null)];
                        // The end of a marker element removes each formatting element after its start.
                        var clearToMarker = function () {
                            for (var entry = actives.pop(); entry; entry = actives.pop()) entry.listed = false;
                            if (groups.length > 1) groups.pop();
                            else groups[0] = Object.create(null);
                        };
                        // Takes a formatting entry out of the list and out of its group.
                        var unlist = function (entry) {
                            var group = entry.group;
                            entry.listed = false;
                            group.count--;
                            if (group.lone === entry) group.lone = null;
                            else group.keyed[entry.key].splice(group.keyed[entry.key].indexOf(entry), 1);
                            actives.splice(actives.lastIndexOf(entry), 1);
                        };
                        var push = function (name, kind, space, tag, link) {
                            var part = '';
                            if (kind === 'foreign' && space === 'svg') part = svgHoldsHtml.test(name) ? 'html' : '';
                            else if (kind === 'foreign' && mathHoldsHtml.test(name)) part = 'text';
                            else if (kind === 'foreign' && name === 'annotation-xml') part = htmlEncoding.test(attributeOfStartTag(tag, encodingName)) ? 'html' : 'xml';
                            open.push(name);
                            kinds.push(kind);
                            spacesOf.push(kind === 'foreign' ? space : 'html');
                            holds.push(part);
                            links.push(link || null);
                            named[name] = (named[name] || 0) + 1;
                            if (kind === 'context') {
                                contexts.push(name);
                                bodies.push(false);
                            }
                            if (kind === 'foreign') foreign++;
                            if (kind !== 'foreign' && markers.test(name)) {
                                actives.push(null);
                                groups.push(Object.create(null));
                            }
                        };
                        var drop = function () {
                            var kind = kinds.pop(), link = links.pop(), name = open.pop();
                            spacesOf.pop();
                            holds.pop();
                            named[name]--;
                            if (kind === 'context') {
                                contexts.pop();
                                bodies.pop();
                            }
                            if (kind === 'foreign') foreign--;
                            if (link) link.open = false;
                            // A tag of a table part ends a cell or a caption with its formatting elements.
                            if (cells && kind === 'context' && /^(td|th|caption)$/.test(name)) clearToMarker();
                            return name;
                        };
                        var dropTo = function (place) {
                            while (open.length > place) drop();
                        };
                        // Takes one element out of the open elements, with each element on top of it in its place.
                        var removeAt = function (place) {
                            if (kinds[place] === 'foreign') foreign--;
                            if (links[place]) links[place].open = false;
                            named[open[place]]--;
                            open.splice(place, 1);
                            kinds.splice(place, 1);
                            spacesOf.splice(place, 1);
                            holds.splice(place, 1);
                            links.splice(place, 1);
                        };
                        // Puts the element of a formatting entry into the open elements at that place.
                        var putAt = function (place, entry) {
                            open.splice(place, 0, entry.name);
                            kinds.splice(place, 0, '');
                            spacesOf.splice(place, 0, 'html');
                            holds.splice(place, 0, '');
                            links.splice(place, 0, entry);
                            named[entry.name]++;
                            entry.open = true;
                        };
                        // The name and the attributes of a start tag, as a browser reads them. For a browser, "<b>"
                        // and "<b/>" are the same tag. Two tags with the same attributes in another sequence or
                        // with other quotes are the same tag too. An inert element reads the attributes.
                        var tagKeys = Object.create(null);
                        var keyOf = function (entry) {
                            var tag = entry.tag, pairs = [];
                            if (entry.key !== undefined) return entry.key;
                            if (!/[^\t\n\f\r \/]/.test(tag.slice(1 + entry.name.length, -1))) return (entry.key = entry.name);
                            if (!(tag in tagKeys)) {
                                valueReader.innerHTML = tag;
                                var read = valueReader.firstChild && valueReader.firstChild.attributes;
                                for (var p = 0; read && p < read.length; p++) pairs.push(read[p].name + '=' + read[p].value);
                                tagKeys[tag] = entry.name + nul + pairs.sort().join(nul);
                            }
                            return (entry.key = tagKeys[tag]);
                        };
                        // The entry of a new formatting element. A browser keeps three formatting elements with the
                        // same name and attributes at most.
                        var format = function (name, tag) {
                            var part = groups[groups.length - 1], group = part[name] || (part[name] = { count: 0, lone: null, keyed: null });
                            var entry = { tag: tag, name: name, open: true, listed: true, group: group };
                            if (!group.count && !group.keyed) {
                                group.lone = entry;
                            } else {
                                if (!group.keyed) {
                                    group.keyed = Object.create(null);
                                    group.keyed[keyOf(group.lone)] = [group.lone];
                                    group.lone = null;
                                }
                                var key = keyOf(entry), same = group.keyed[key] || (group.keyed[key] = []);
                                if (same.length >= 3) unlist(same[0]);
                                same.push(entry);
                            }
                            group.count++;
                            actives.push(entry);
                            return entry;
                        };
                        // The last formatting element of that name after the last marker, or null.
                        var activeOf = function (name) {
                            var group = groups[groups.length - 1][name];
                            if (!group || !group.count) return null;
                            for (var a = actives.length - 1; a >= 0 && actives[a]; a--) if (actives[a].name === name) return actives[a];
                            return null;
                        };
                        // The number of formatting elements that a browser opens again at the next text.
                        var waiting = function () {
                            var number = 0;
                            for (var a = actives.length - 1; a >= 0 && actives[a] && !actives[a].open; a--) number++;
                            return number;
                        };
                        // A browser opens each formatting element that a block ended again at the next text or
                        // inline element. The time of the parser grows with the square of their number.
                        var openAgain = function () {
                            var number = waiting();
                            rebuilt += number * number;
                            for (var a = actives.length - number; a < actives.length; a++) {
                                actives[a].open = true;
                                push(actives[a].name, '', 'html', '', actives[a]);
                            }
                        };
                        // True when a browser reads a start tag of that name as HTML in the current element.
                        var readsHtml = function (name) {
                            var top = open.length - 1;
                            if (top < 0 || kinds[top] !== 'foreign' || holds[top] === 'html') return true;
                            return (holds[top] === 'text' && name !== 'mglyph' && name !== 'malignmark') || (holds[top] === 'xml' && name === 'svg');
                        };
                        // The namespace of a start tag, as namespaces() finds it. A tag of breaksOut ends each SVG
                        // or MathML element on top, up to a part that holds HTML.
                        var namespaceOf = function (name, tag) {
                            var html = readsHtml(name);
                            if (!html && (breaksOut.test(name) || (name === 'font' && attributeOfStartTag(tag, fontBreaksOut) !== null))) {
                                while (!readsHtml('')) drop();
                                html = true;
                            }
                            if (!html) return spacesOf[open.length - 1];
                            return name === 'svg' || name === 'math' ? name : 'html';
                        };
                        // The place of the nearest open HTML element with one of those names, or -1. The search ends
                        // at an element that the stop pattern names. It also ends at a part of an svg or math
                        // element that holds HTML, unless the search is for a table.
                        var nearest = function (names, stop, forTable) {
                            for (var n = open.length - 1; n >= 0; n--, steps++) {
                                if (kinds[n] === 'foreign') {
                                    if (holds[n] && !forTable) return -1;
                                } else if (names.test(open[n])) {
                                    return n;
                                } else if (stop.test(open[n])) {
                                    return -1;
                                }
                            }
                            return -1;
                        };
                        // The end tag of a formatting element, as a browser reads it. The result is false when
                        // no such element is in the list. Else the tag ends that element, and each element on
                        // top of it up to the first block. A block and a formatting element on top of it stay.
                        // - A browser reads the tag in eight rounds at most. Each round takes the formatting element
                        //   out of the open elements, and puts a copy of it after the first block on top of it.
                        //   Between the two, only a formatting element among the three elements before the block stays.
                        // - A round with no block ends the formatting element and each element on top of it. After
                        //   eight rounds with a block, the copy and each later element stay open.
                        // - copied: true when a round put a copy in the place of the formatting element.
                        var adopt = function (name) {
                            var top = open.length - 1, round, s;
                            copied = false;
                            // An open element of that name on top that is not in the list ends alone.
                            if (top >= 0 && kinds[top] !== 'foreign' && open[top] === name && !(links[top] && links[top].listed) && activeOf(name)) {
                                drop();
                                return true;
                            }
                            for (round = 0; round < 8; round++) {
                                var entry = activeOf(name), place = entry ? links.lastIndexOf(entry) : -1, block = -1, near = null, gone = 0;
                                if (!entry) return round > 0;
                                steps += place < 0 ? open.length : open.length - place;
                                // A block ended that element before: a browser does not open it again.
                                if (place < 0) {
                                    unlist(entry);
                                    return true;
                                }
                                for (s = open.length - 1; s > place; s--) if (kinds[s] === 'foreign' ? holds[s] : scopes.test(open[s])) return true;
                                for (s = place + 1; s < open.length && block < 0; s++) if (kinds[s] !== 'foreign' && special.test(open[s])) block = s;
                                if (block < 0) {
                                    unlist(entry);
                                    dropTo(place);
                                    return true;
                                }
                                for (s = block - 1; s > place; s--) {
                                    var link = links[s];
                                    if (link && link.listed && block - s <= 3) {
                                        near = near || link;
                                        continue;
                                    }
                                    if (link && link.listed) unlist(link);
                                    removeAt(s);
                                    gone++;
                                }
                                removeAt(place);
                                putAt(block - gone, entry);
                                copied = true;
                                // In the list, the copy goes after the formatting element nearest to the block.
                                if (near) {
                                    actives.splice(actives.indexOf(entry), 1);
                                    actives.splice(actives.indexOf(near) + 1, 0, entry);
                                    // The entries with the same name and attributes stay in the sequence of the list.
                                    var same = entry.group.keyed && entry.group.keyed[entry.key];
                                    if (same && same.length > 1) same.sort(function (one, other) { return actives.indexOf(one) - actives.indexOf(other); });
                                }
                            }
                            return true;
                        };
                        // The elements that a start tag ends before it opens its own element, as a browser does.
                        // The result is false for a select tag in a select element, which a browser ignores.
                        var endsForStartTag = function (name) {
                            var found, entry;
                            // In a table, outside a cell and a caption, a table tag ends that table.
                            if (name === 'table' && named.table && (found = nearest(/^table$/, /^(td|th|caption|template)$/, true)) >= 0) dropTo(found);
                            // A li tag ends the li element below a div, address or p element. A dd or dt tag ends
                            // the dd or dt element below a div, address or p element.
                            if (/^(li|dd|dt)$/.test(name) && (name === 'li' ? named.li : named.dd || named.dt) && (found = nearest(name === 'li' ? /^li$/ : /^d[dt]$/, itemStop)) >= 0) dropTo(found);
                            if (closesP.test(name) && named.p && (found = nearest(/^p$/, buttonScope)) >= 0) dropTo(found);
                            // A second a tag ends the first a element, also one that a scope element hides. A copy
                            // of that element stays.
                            if (name === 'a' && (entry = activeOf('a'))) {
                                adopt('a');
                                if (entry.listed && !copied) {
                                    unlist(entry);
                                    if (links.lastIndexOf(entry) >= 0) removeAt(links.lastIndexOf(entry));
                                }
                            }
                            if (name === 'nobr' && named.nobr && nearest(/^nobr$/, scopes) >= 0) adopt('nobr');
                            if (name === 'button' && named.button && (found = nearest(/^button$/, scopes)) >= 0) dropTo(found);
                            // An input or a select tag ends an open select element.
                            if ((name === 'input' || name === 'select') && named.select && (found = nearest(/^select$/, scopes)) >= 0) {
                                dropTo(found);
                                if (name === 'select') return false;
                            }
                            // In a select element, an optgroup, option or hr tag ends the p, li and option elements on
                            // top. In a ruby element, a tag of a ruby part does the same.
                            var except = name === 'option' ? 'optgroup' : /^r[pt]$/.test(name) ? 'rtc' : '';
                            if (/^(optgroup|option|hr|rb|rtc|rp|rt)$/.test(name) && (/^r/.test(name) ? named.ruby : named.select) && nearest(/^r/.test(name) ? /^ruby$/ : /^select$/, scopes) >= 0) {
                                while (kinds[kinds.length - 1] !== 'foreign' && endedOnTop.test(open[open.length - 1] || '') && open[open.length - 1] !== except) drop();
                            }
                            if (!noReopen.test(name)) openAgain();
                            return true;
                        };
                        // Ends the elements that the start tag of a table part ends in a table, as a browser does. A
                        // tag of a table part ends the content of the cell, of the row or of the caption before it.
                        // A tag of a table part also ends each element that the table holds outside a cell.
                        var endsForTablePart = function (name) {
                            var cell = /^t[dh]$/.test(name);
                            cells = true;
                            for (var c = open.length - 1; c >= 0; c--) {
                                if (kinds[c] !== 'context') continue;
                                var part = open[c];
                                if (part === 'template' || (part === 'colgroup' && name === 'col')) break;
                                if (part === 'table' || (part === 'tr' && cell) || (/^t(body|head|foot)$/.test(part) && (cell || name === 'tr'))) {
                                    dropTo(c + 1);
                                    break;
                                }
                                dropTo(c);
                            }
                            cells = false;
                        };
                        // The sum for the time of the parser after the markup from one place to another. Each start tag
                        // counts as an open element, and each end tag as a search through all of them. The result is
                        // Infinity when that markup opens too many elements. The sum grows with the square of the number
                        // of tags, so about 6,000 start tags with their end tags pass its limit.
                        // - A browser adds a tbody element for a table element and a tr element for a cell. So the
                        //   start tag of a table or of a cell counts two times.
                        // - A browser can open each later formatting element again in each later block. So each such
                        //   start tag counts as an element that a browser opens again. A browser keeps one a
                        //   element at most to open again, and three elements with the same start tag.
                        // - To the end of the markup, each formatting element of the list counts in the same way. This
                        //   includes one that is open at that place: a later end tag can end it.
                        // - To the end tag of a template element, none of them counts. A browser opens no formatting
                        //   element from before that element again in it.
                        // - To the end of the markup, each formatting element of the list that is not open counts as an
                        //   open element. The end of a marker element lets a browser open such an element again.
                        var laterTag = /<(\/?)([a-z][^\t\n\f\r \/>]*)/gi;
                        var opensTooManyAfter = function (from, work, to) {
                            var whole = to === source.length, now = open.length + (whole ? 0 : waiting()), starts = 0, ends = 0, later, again = [], more = 0;
                            for (var listed = 0; whole && listed < actives.length; listed++) {
                                if (!actives[listed]) continue;
                                more++;
                                if (!actives[listed].open) now++;
                            }
                            laterTag.lastIndex = from;
                            while ((later = laterTag.exec(source)) && later.index < to) {
                                var laterName = lowerCase(later[2]), same = 0;
                                if (later[1]) ends++;
                                else starts += /^(table|td|th)$/.test(laterName) ? 2 : 1;
                                if (!later[1] && formatting.test(laterName)) {
                                    tokens.lastIndex = later.index;
                                    var laterKey = laterName === 'a' ? 'a' : (tokens.exec(source) || later)[0].slice(1);
                                    for (var g = 0; g < again.length; g++) if (again[g] === laterKey) same++;
                                    if (same < (laterName === 'a' ? 1 : 3)) again.push(laterKey);
                                }
                                rebuilt += (more + again.length) * (more + again.length);
                                if (rebuilt > mostReopened || now + starts > mostOpenElements) return Infinity;
                            }
                            return work + 2 * (starts * now + starts * (starts + 1) / 2 + ends * (now + starts + maybe));
                        };
                        // Moves a reader of tokens to the place after the text of a raw text element and after its
                        // end tag.
                        var skipText = function (reader, name) {
                            var rawEnd = new RegExp('</' + name + '(?=[\\t\\n\\f\\r />])', 'ig'), rawStop = name === 'script' ? scriptEnd(source, reader.lastIndex) : -1;
                            rawEnd.lastIndex = reader.lastIndex;
                            if (name === 'script') reader.lastIndex = rawStop < source.length ? rawStop - '</script'.length : rawStop;
                            else reader.lastIndex = name === 'plaintext' || !rawEnd.exec(source) ? source.length : rawEnd.lastIndex - name.length - 2;
                            // The end tag of the element goes too, so that the count reads no text in it.
                            if (reader.lastIndex < source.length && !reader.exec(source)) reader.lastIndex = source.length;
                        };
                        // The place of the end tag of a template element that starts with a table part at that
                        // place, or -1. After that end tag, the count follows its rules again (design D7). The result
                        // is -1 when the count cannot know the formatting elements that a browser opens again after
                        // the element:
                        // - A cell is open at the end tag of a template element. Its marker then stays in the list of
                        //   the browser.
                        // - The element holds a tag of unsureInTemplate. Such a tag can add a marker, or make a table, an
                        //   svg or a math element, whose rules this search does not follow.
                        // levels: one entry for each open template element. base is '' before the first start tag of the
                        // element. Then it is 'body', or 'table', 'tbody' or 'tr' for the table part that a browser reads
                        // the tags in. section, row and cell tell the table section, the row and the cell that are open in it.
                        var unsureInTemplate = /^(svg|math|table|caption|col|colgroup|applet|object|marquee)$/;
                        var templateEnd = function (from) {
                            var reader = browserTokens(), levels = [{ base: '', section: '', row: false, cell: '' }], found;
                            reader.lastIndex = from;
                            while ((found = reader.exec(source))) {
                                if (found[1]) {
                                    reader.lastIndex = afterToken(source, found, false);
                                    continue;
                                }
                                var name = lowerCase(found[3]), level = levels[levels.length - 1], tabled = level.base && level.base !== 'body';
                                if (found[2]) {
                                    if (name === 'template') {
                                        if (level.cell) return -1;
                                        levels.pop();
                                        if (!levels.length) return found.index;
                                    } else if (!tabled) {
                                        continue;
                                    } else if (name === 'td' || name === 'th') {
                                        if (level.cell === name) level.cell = '';
                                    // The end tag of a row or of a table section ends its element, with the cell in it. A
                                    // table end tag ends the row and the section when no cell is open.
                                    } else if (name === 'tr' ? level.row : name === 'table' ? !level.cell : level.section === name) {
                                        level.cell = '';
                                        level.row = false;
                                        if (name !== 'tr') level.section = '';
                                    }
                                    continue;
                                }
                                if (unsureInTemplate.test(name)) return -1;
                                if (!level.base && !headTags.test(name)) {
                                    level.base = name === 'tr' ? 'tbody' : /^t[dh]$/.test(name) ? 'tr' : /^t(body|head|foot)$/.test(name) ? 'table' : 'body';
                                    tabled = level.base !== 'body';
                                }
                                if (name === 'template') {
                                    levels.push({ base: '', section: '', row: false, cell: '' });
                                } else if (rawText.test(name)) {
                                    skipText(reader, name);
                                // A cell tag and a row tag end the open cell. A browser adds a row for a cell, and a table
                                // section for a row. It ignores a tr tag in a template element that starts with a cell.
                                } else if (tabled && /^(td|th|tr)$/.test(name)) {
                                    if (level.base === 'table') level.section = level.section || 'tbody';
                                    level.row = level.base !== 'tr';
                                    level.cell = name === 'tr' ? '' : name;
                                } else if (tabled && /^t(body|head|foot)$/.test(name)) {
                                    level.cell = '';
                                    level.row = false;
                                    if (level.base === 'table') level.section = name;
                                }
                            }
                            return -1;
                        };
                        // Ends the open elements for an end tag, as a browser does. An end tag of any heading
                        // ends the open heading.
                        var end = function (name) {
                            // In an svg or math element, a browser reads an end tag of p or br as a start tag of
                            // breaksOut. In a colgroup element, another end tag ends that element first.
                            if (name === 'p' || name === 'br') while (!readsHtml('')) drop();
                            if (open[open.length - 1] === 'colgroup' && kinds[kinds.length - 1] === 'context' && !/^(colgroup|col|template)$/.test(name)) drop();
                            var top = open.length - 1, i, capital = svgNameWithCapital.test(name);
                            // In an svg element, Chrome gives an end tag its SVG name, such as foreignObject. That tag
                            // then ends an SVG element only, and no HTML element. In a math element, such a tag keeps
                            // its name in lower case, so it ends a MathML element only.
                            var onSvg = top >= 0 && kinds[top] === 'foreign' && spacesOf[top] === 'svg';
                            // An end tag ends an SVG or a MathML element only when no HTML element is on top of it.
                            for (i = top; i >= 0 && kinds[i] === 'foreign' && named[name]; i--, steps++) {
                                if (open[i] === name && (!capital || spacesOf[i] === (onSvg ? 'svg' : 'math'))) {
                                    dropTo(i);
                                    return;
                                }
                            }
                            if (onSvg && capital) return;
                            // A browser reads an end tag of br as a br start tag.
                            if (name === 'br') {
                                openAgain();
                                return;
                            }
                            if (formatting.test(name) && adopt(name)) return;
                            // A form end tag ends the elements with an optional end tag on top, such as dd, and
                            // then the form element only. With a template element open, Chrome ignores that end tag.
                            if (name === 'form') {
                                if (inTemplate()) return;
                                var form = formSet && named.form ? nearest(/^form$/, scopes) : -1;
                                formSet = false;
                                while (form >= 0 && open.length - 1 > form && kinds[kinds.length - 1] !== 'foreign' && endedOnTop.test(open[open.length - 1])) drop();
                                if (form >= 0) removeAt(form);
                                return;
                            }
                            if (!(/^h[1-6]$/.test(name) ? named.h1 || named.h2 || named.h3 || named.h4 || named.h5 || named.h6 : named[name])) return;
                            var inScope = endsInScope.test(name), scope = scopeOf(name), heading = /^h[1-6]$/.test(name);
                            var partScope = tableParts.test(name) || name === 'template';
                            for (i = top; i >= 0; i--, steps++) {
                                // A part of an svg or math element that holds HTML is a scope, but not for the end
                                // tag of a table part. An element with the name of an HTML block, such as an SVG
                                // address element, is no scope.
                                if (kinds[i] === 'foreign') {
                                    if (holds[i] && !partScope) return;
                                } else if (open[i] === name || (heading && /^h[1-6]$/.test(open[i]))) {
                                    break;
                                } else if ((inScope ? scope : special).test(open[i])) {
                                    return;
                                }
                            }
                            if (i < 0) return;
                            cells = partScope && name !== 'template';
                            dropTo(i + 1);
                            cells = false;
                            drop();
                            if (markers.test(name)) clearToMarker();
                        };
                        // Without the added ">", each of many tags with no ">" reads to the end of the markup.
                        // textFrom: the end of the last token. Text between it and the next token is a text node.
                        for (var textFrom = 0, work = 0; (token = tokens.exec(source)); textFrom = tokens.lastIndex) {
                            if (steps > mostSteps) return true;
                            var at = token.index, last = open.length - 1;
                            work += (at > textFrom ? 2 : 1) * (open.length + waiting());
                            if (work > mostWork) return true;
                            // A text in HTML opens the formatting elements again. In a table outside a cell, white
                            // space does not, and another text ends an open colgroup element.
                            if (at > textFrom && (last < 0 || kinds[last] !== 'foreign' || holds[last] === 'html' || holds[last] === 'text')) {
                                var inTableText = kinds[last] === 'context' && /^(table|tbody|thead|tfoot|tr|colgroup)$/.test(open[last]);
                                var blank = !/[^\t\n\f\r ]/.test(source.slice(textFrom, at));
                                if (!blank && inTableText && open[last] === 'colgroup') drop();
                                if (!(blank && inTableText)) openAgain();
                            }
                            if (token[1]) {
                                tokens.lastIndex = afterToken(source, token, kinds[kinds.length - 1] === 'foreign');
                                continue;
                            }
                            var name = lowerCase(token[3]), tag = token[0], waits = waiting();
                            rebuilt += waits * waits;
                            if (rebuilt > mostReopened) return true;
                            var inner = contexts.length - 1;
                            if (token[2]) {
                                if (!foreign) maybe = 0;
                                // A void tag in the content of an svg or math element, such as input, can be an open
                                // SVG element. A browser searches such elements at each later end tag.
                                work += maybe;
                                // Before the first start tag in a template element, a browser ignores each other end tag.
                                if (inner < 0 || contexts[inner] !== 'template' || bodies[inner] || name === 'template') end(name);
                                continue;
                            }
                            // The first start tag in a template element decides how a browser reads the later tags of
                            // that element. A tag of headTags decides nothing. After another tag than a table part, a
                            // browser reads them as a body does. After a table part, it reads them with the rules of a
                            // table, which the count does not follow. The count then takes each start tag as an open
                            // element, to the end tag of that template element (templateEnd, opensTooManyAfter, design
                            // D7). With no such end tag, it does so to the end of the markup.
                            if (inner >= 0 && contexts[inner] === 'template' && !bodies[inner] && !headTags.test(name)) {
                                if (name === 'col' || (name !== 'table' && tableParts.test(name))) {
                                    var stop = inner === 0 && part ? -1 : templateEnd(at);
                                    work = opensTooManyAfter(at, work, stop < 0 ? source.length : stop);
                                    if (stop < 0 || work > mostWork) return work > mostWork;
                                    tokens.lastIndex = stop;
                                    continue;
                                }
                                bodies[inner] = true;
                            }
                            // In a colgroup element, a tag other than col ends that element.
                            if (open[open.length - 1] === 'colgroup' && kinds[kinds.length - 1] === 'context' && name !== 'col' && name !== 'template') {
                                drop();
                                inner = contexts.length - 1;
                            }
                            // A browser opens the formatting elements again before an svg or a math element in HTML.
                            if ((name === 'svg' || name === 'math') && readsHtml(name)) openAgain();
                            var ns = namespaceOf(name, tag), html = ns === 'html', kind = html ? '' : 'foreign';
                            if (!foreign) maybe = 0;
                            if (html && name === 'form') {
                                // A browser ignores a form start tag after another one, up to the next form end tag,
                                // unless a template element is open. Directly in a table, the tag makes a form
                                // element that ends at once.
                                if (!inTemplate() && formSet) continue;
                                if (!inTemplate()) formSet = true;
                                if (inner >= 0 && /^(table|tbody|thead|tfoot|tr)$/.test(contexts[inner])) continue;
                            }
                            if (html && !ignoredInBody.test(name) && !(name !== 'table' && tableParts.test(name)) && !endsForStartTag(name)) continue;
                            if (html && name === 'col' && contexts.length && contexts[inner] !== 'template') {
                                endsForTablePart(name);
                                // A browser adds a colgroup element for a col tag directly in a table element.
                                if (open[open.length - 1] === 'table' && kinds[kinds.length - 1] === 'context') push('colgroup', 'context', 'html', '');
                            }
                            if (html && (voidElements.test(name) || ignoredInBody.test(name))) { if (foreign) maybe++; continue; }
                            // A "/" at the end of a value with no quotes is a part of that value.
                            if (!html && tag.slice(-2) === '/>' && !(token[4] && token[4].slice(-1) === '/')) continue;
                            if (html && rawText.test(name)) {
                                skipText(tokens, name);
                                continue;
                            }
                            if (html && name !== 'table' && tableParts.test(name)) {
                                // A browser ignores the tag of a table part outside a table.
                                if (!contexts.length || contexts[inner] === 'template') { if (foreign) maybe++; continue; }
                                kind = 'context';
                            } else if (html && (name === 'table' || name === 'template')) {
                                kind = 'context';
                            }
                            if (kind === 'context' && name !== 'table' && name !== 'template') endsForTablePart(name);
                            if (hasOwn(endsOnTop, name) && html && open.length && kinds[kinds.length - 1] !== 'foreign' && endsOnTop[name].test(open[open.length - 1])) drop();
                            // A browser adds a tbody element for a row or a cell directly in a table element. A
                            // browser adds a tr element for a cell directly in a table section.
                            if (/^(tr|td|th)$/.test(name) && kind === 'context' && open[open.length - 1] === 'table') push('tbody', 'context', 'html', '');
                            if ((name === 'td' || name === 'th') && kind === 'context' && /^(tbody|thead|tfoot)$/.test(open[open.length - 1] || '')) push('tr', 'context', 'html', '');
                            push(name, kind, ns, tag, html && kind === '' && formatting.test(name) ? format(name, tag) : null);
                            if (open.length + waiting() > mostOpenElements) return true;
                        }
                        return false;
                    };
                    // The element that holds the markup in the inert document. A page reads content in its body.
                    // An insert and a paste are a part of content: they can be table cells for the cell of
                    // the caret. A browser drops a td tag in a body, and in a td element. In a template element,
                    // it reads each such part as written. TinyMCE then puts the part into its place.
                    // - At a caret in an element of svg or MathML, a browser reads an insert with the rules of that
                    //   element. So the holder is then a copy of the elements around the caret (caretContext).
                    var holderFor = function (inert, part) {
                        var holder = part ? inert.createElement('template') : inert.body;
                        if (!part || !caretContext) return holder;
                        holder.innerHTML = caretContext.join('');
                        for (var inner = holder.content; inner.lastChild; inner = inner.lastChild);
                        return inner;
                    };
                    // Chrome reads simple markup with a second, fast parser. That parser reads some character
                    // references in another way than a page: "&ltp; a" in a value becomes "<p; a". A comment
                    // at the end of the markup makes Chrome use the parser of a page. The comment goes after
                    // the read. When the markup ends in an open tag or comment, that comment is a part of it.
                    // The markup is then read again alone.
                    // - The parent of that comment can be a form element, which gives each of its controls
                    //   as a property. So the code removes that comment with the removeChild method of the
                    //   Node class.
                    // - A browser ignores one line feed directly after a pre or textarea start tag, and writes
                    //   the element without it. With one more line feed, a pre element got a line feed too many
                    //   when the browser opened an i element again in it. The markup of that pre element then
                    //   starts with a tag, and the next read ignores no line feed. So such a start tag gets a mark
                    //   (lineFeedForBrowser), and firstLines puts a line feed at the start of each element
                    //   with the mark. An element whose text starts with a line feed gets one too: a browser
                    //   also ignores a "&#10;" reference directly after such a start tag.
                    // - A mark that the browser read as text, such as the text of a comment, goes from that
                    //   text. When a mark is lost, the result is null, and TinyMCE reads the markup alone.
                    // - A browser opens an i element with no end tag again in a plaintext element. The next read
                    //   takes the tags of that i element as text. So firstLines gives NaN for such a plaintext
                    //   element. The result is then null too.
                    var endMark = 'cama-end-' + paragraph_mark, lastChildOf = domGetter('lastChild');
                    var lineName = 'data-cama-line-' + paragraph_mark, lineMark = ' ' + lineName + '="1"';
                    var firstLines = function (root) {
                        var found = root.querySelectorAll('pre, textarea, template, plaintext'), marked = 0;
                        for (var i = 0; i < found.length; i++) {
                            var element = found[i], first = element.firstChild;
                            if (element.namespaceURI !== 'http://www.w3.org/1999/xhtml') continue;
                            if (element.content) { marked += firstLines(element.content); continue; }
                            if (element.localName === 'plaintext') { if (element.firstElementChild) marked = NaN; continue; }
                            var mark = element.hasAttribute(lineName);
                            if (mark) { element.removeAttribute(lineName); marked++; }
                            if (mark || (first && first.nodeType === 3 && first.data.charAt(0) === '\n')) element.insertBefore(element.ownerDocument.createTextNode('\n'), first);
                        }
                        return marked;
                    };
                    var writtenByBrowser = function (markup, part) {
                        var holder = holderFor(document.implementation.createHTMLDocument(''), part);
                        var source = lineFeedForBrowser(markup, lineMark);
                        holder.innerHTML = source + '<!--' + endMark + '-->';
                        var last = null, next = holder.content || holder;
                        while (next) {
                            last = next;
                            next = lastChildOf(nodeNameOf(last) === 'TEMPLATE' ? last.content : last);
                        }
                        if (nodeTypeOf(last) === 8 && last.nodeValue === endMark) Node.prototype.removeChild.call(parentOf(last), last);
                        else holder.innerHTML = source;
                        var marks = source.split(lineMark).length - 1, inPre = firstLines(holder.content || holder);
                        var written = holder.innerHTML.split(lineMark);
                        return inPre + written.length - 1 === marks ? written.join('') : null;
                    };
                    // A page with scripts reads a noscript element as raw text. The inert document reads its content
                    // as markup, and a b element with no end tag there made each later text bold. So that document
                    // gets an empty noembed element with a mark in the place of each noscript element. Each
                    // noscript element comes back after the read.
                    // - Each document reads a noembed element as raw text. So the inert document opens no
                    //   formatting element again before it, as a page does before a noscript element.
                    // - The noembed element gets the attributes of the noscript start tag, and the browser reads them.
                    // - The search reads the tokens as a browser reads them (browserTokens). A noscript tag in a
                    //   comment, in a value or in the text of another element, such as script, is no tag.
                    // - In an svg or math element, a noscript element and each element of textElement hold
                    //   markup.
                    // - A tag that needs the ">" that the search adds is no tag for a browser. The search ends
                    //   there.
                    // - A template element can ignore a noscript start tag after a col start tag (scriptsOf). That
                    //   noscript element gets no noembed element, and the browser drops the tag with its text.
                    var noscriptMark = 'data-cama-noscript-' + paragraph_mark + '-';
                    var noscriptHolder = new RegExp('<noembed ' + noscriptMark + '(\\d+)=""([^>]*)></noembed>', 'g');
                    var withoutNoscript = function (markup, contents) {
                        if (!/<noscript/i.test(markup)) return markup;
                        var tracks = foreignName.test(markup) || (templateStart.test(markup) && colStart.test(markup));
                        var source = markup + '>', out = '', index = 0, token, spaces = namespaces(tracks || !!caretContext), tags = browserTokens();
                        var read;
                        opensAround(spaces);
                        while ((token = (read = tags.lastIndex, tags.exec(source)))) {
                            spaces.between(source, read, token.index);
                            if (token[1]) {
                                var section = spaces.current() !== 'html';
                                tags.lastIndex = afterToken(source, token, section);
                                if (section) sectionText(spaces, source, token, tags.lastIndex, markup.length);
                                continue;
                            }
                            var tag = token[0], start = tags.lastIndex, name = lowerCase(token[3]);
                            if (start > markup.length) break;
                            if (token[2]) { spaces.end(name); continue; }
                            var ns = spaces.of(name, tag);
                            if (ns !== 'html' || !textElement.test(name) || spaces.ignores(name)) {
                                // A "/" at the end of a value with no quotes is a part of that value.
                                var closed = tag.slice(-2) === '/>' && !(token[4] && token[4].slice(-1) === '/');
                                if (ns === 'html' ? !voidElements.test(name) : !closed) spaces.open(name, ns, tag);
                                continue;
                            }
                            var endTag = new RegExp('</' + name + '(?=[\\t\\n\\f\\r />])|$', 'ig');
                            endTag.lastIndex = start;
                            var end = endTag.exec(markup).index;
                            if (name === 'script') {
                                var scriptStop = scriptEnd(source, start);
                                end = scriptStop < source.length ? scriptStop - '</script'.length : markup.length;
                            }
                            tags.lastIndex = end;
                            if (name !== 'noscript') {
                                // The search reads the end tag of that element here. That tag ends no element of the list.
                                if (end < markup.length) tags.exec(source);
                                continue;
                            }
                            // The end tag as written, when it has its ">". Without it, the element ends with the markup.
                            var whole = end < markup.length && tags.exec(source) && tags.lastIndex <= markup.length;
                            var after = whole ? tags.lastIndex : markup.length;
                            out += markup.slice(index, token.index) + '<noembed ' + noscriptMark + contents.length + '=""' + tag.slice(1 + token[3].length) + '</noembed>';
                            contents.push([token[3], markup.slice(start, end) + (whole ? markup.slice(end, after) : '</noscript>')]);
                            index = tags.lastIndex = after;
                        }
                        return out + markup.slice(index);
                    };
                    mediaForBrowser = function (markup) {
                        var read = withoutNoscript(markup, []);
                        return opensTooMany(read) ? null : read;
                    };
                    // The same step for markup that goes in at a caret, with the elements around that caret.
                    // - Each noembed element then gets the text of its noscript element with no tag, so a test
                    //   for text in the markup reads that text.
                    // - The noscript element comes back in the place of its noembed element, also with that text.
                    var heldNoscript = new RegExp('<noembed ' + noscriptMark + '(\\d+)=""([^>]*)>[^<]*</noembed>', 'g');
                    noscriptAside = function (markup, contents, context) {
                        var outer = caretContext;
                        caretContext = context;
                        try { return withoutNoscript(markup, contents); } finally { caretContext = outer; }
                    };
                    noscriptTexts = function (root, contents) {
                        for (var c = 0; c < contents.length; c++) {
                            var held = DocumentFragment.prototype.querySelector.call(root, 'noembed[' + noscriptMark + c + ']');
                            if (held) held.textContent = contents[c][1].replace(/<[^>]*>/g, '');
                        }
                    };
                    noscriptBack = function (markup, contents) {
                        return markup.replace(heldNoscript, function (all, number, attributes) { return '<' + contents[number][0] + attributes + '>' + contents[number][1]; });
                    };
                    // TinyMCE puts a marker for the caret at the end of the markup of an insert. A browser puts
                    // that marker into an element with no end tag, and opens the element again for it. So
                    // the browser does not read the marker. Before a no-break space, TinyMCE adds a space after the
                    // marker, and that space stays with the marker.
                    var caretMarker = /<span id="mce_marker"[^>]*>[^<]*<\/span> ?$/;
                    // At a caret in an element of svg or MathML, a page can read the end of the markup after that
                    // element (inTwoParts).
                    asBrowserReads = function (markup, part) {
                        if (typeof markup !== 'string' || markup.indexOf('<') < 0) return markup;
                        if (!part) return readByBrowser(markup, part);
                        return inTwoParts(markup, caretContext, function (source, context) {
                            var outer = caretContext;
                            caretContext = context;
                            try { return readByBrowser(source, part); } finally { caretContext = outer; }
                        });
                    };
                    var readByBrowser = function (markup, part) {
                        if (typeof markup !== 'string' || markup.indexOf('<') < 0) return markup;
                        var marker = (caretMarker.exec(markup) || [''])[0], source = marker ? markup.slice(0, -marker.length) : markup;
                        var tags = tagsForTinymce(source);
                        if (tags === null) return markup;
                        var contents = [], restored = 0, read = withoutNoscript(source, contents);
                        if (opensTooMany(read, part)) return markup;
                        read = writtenByBrowser(read, part);
                        if (read === null) return markup;
                        read = read.replace(noscriptHolder, function (all, number, attributes) {
                            restored++;
                            return '<' + contents[number][0] + attributes + '>' + contents[number][1];
                        });
                        // The search of withoutNoscript has only the rules of a browser that the list of namespaces
                        // has. Past the limits of that list, it has no rule that needs the list. One such rule is the
                        // end of a p element at a div start tag. So the noembed element for a noscript element can be in the
                        // text of a CDATA section of an svg element. The noscript element cannot come back from that
                        // text. TinyMCE then reads the markup alone.
                        if (restored !== contents.length) return markup;
                        // A browser drops a tag with no end at the end of the markup, and TinyMCE keeps it as text.
                        // That difference alone does not change the markup of the author. When TinyMCE reads an
                        // element in that tag, such as a br tag after a comment start, the browser reading applies.
                        var readTags = tagsForTinymce(read);
                        if (readTags === tags) return markup;
                        var closedTags = tagsForTinymce(withoutOpenTag(source));
                        return readTags === closedTags && tagsWithNoText(tags) === tagsWithNoText(closedTags) ? markup : read + marker;
                    };
                    // TinyMCE parses markup that goes in at the caret with the name of the element at the caret. For
                    // that parse, the search gets the elements of svg and MathML around the caret (caretContext).
                    editor.parser.parse = function (markup, args) {
                        var outer = caretContext;
                        caretContext = args && (args.context || args.selection) ? sidesOfCaret().context : null;
                        try { return parseAsBrowser.apply(this, arguments); } finally { caretContext = outer; }
                    };
                    var parseAsBrowser = function (markup, args) {
                        // TinyMCE reads only a String. It stops with an error for each other value.
                        if (typeof markup !== 'string') return parseAsTinymce.apply(this, arguments);
                        var parser = this, given = [].slice.call(arguments), strictNames = null;
                        // The browser reads content, and the markup that goes in at the caret. It does not read
                        // the top block of the caret, which TinyMCE parses again for an insert.
                        if (args && args.insert && !args.selection) markup = asBrowserReads(restoreAnchors(markup), !!args.context);
                        var parse = function () { return parseAsTinymce.apply(parser, given); };
                        given[0] = carryNames(restoreAnchors(markup), null, true, false, args && (args.context || args.selection) ? sidesOfCaret() : null);
                        // The schema has no child rule for an element that it does not know, such
                        // as a custom element. TinyMCE then moved a p or li element with no end
                        // tag out of such an element. So each such element of the markup gets the
                        // child rule of a div element (addUnknown), and readRules makes the second
                        // set of it.
                        // - An element that ends a p element gets no such rule, such as search. The
                        //   editor makes a div element of a p element that holds it (closesParagraph).
                        // - An element with raw text, such as script, gets none either. TinyMCE moves
                        //   the marker of an insert into an element that permits a span element.
                        var tagNames = /<([A-Za-z][A-Za-z0-9\-_:.]*)/g, rawNames = editor.schema.getSpecialElements(), tagFound;
                        while ((tagFound = tagNames.exec(given[0]))) {
                            var lowered = tagFound[1].toLowerCase();
                            if (!hasOwn(children, lowered) && !closesParagraph.test(lowered) && !hasOwn(rawNames, lowered)) addUnknown(lowered);
                        }
                        // The names come from the parse that TinyMCE makes for the insert, which
                        // has a context. A listener of the insert can call the parser before it,
                        // and before TinyMCE removes the selected content. After that parse, the
                        // names apply to the two other calls of TinyMCE for the insert. They are
                        // the call for the selection, and the call with no arguments. A call of a
                        // listener for other markup gets the rules for content.
                        if (insert && ((args && args.context) || (insert.strictNames && (!args || args.selection)))) {
                            if (!insert.strictNames) {
                                insert.strictNames = aroundTheCaret();
                                insert.inParagraph = !!editor.dom.getParent(editor.selection.getNode(), 'p');
                            }
                            strictNames = insert.strictNames;
                        } else if (args && args.selection) {
                            strictNames = aroundTheCaret();
                        } else if (args && args.isRootContent && !args.context) {
                            strictNames = {};
                        }
                        var root = strictNames ? withRules(strictNames, parse) : parse();
                        // TinyMCE read a white-space text outside each white-space element (shield).
                        if (given[0].indexOf(shieldStart) >= 0 && shieldOutside(root)) {
                            given[0] = carryNames(unshield(restoreAnchors(markup)), null, true, true);
                            root = strictNames ? withRules(strictNames, parse) : parse();
                        }
                        if (given[0].indexOf(spaceMark) >= 0 || given[0].indexOf(breakComment) >= 0 || given[0].indexOf(commentMark) >= 0) dropMarks(root);
                        if (given[0].indexOf(nameStart) >= 0 || given[0].indexOf(typeMask) >= 0 || given[0].indexOf(shieldStart) >= 0 || given[0].indexOf(tagStartText) >= 0) restoreTree(root);
                        // At a caret in an element of svg or MathML that holds no HTML, the markup goes in as it is.
                        // TinyMCE writes the paragraph again for an insert that is not valid, and the content
                        // after the caret then left the svg element.
                        if (insert && insert.inParagraph && args && args.context && !args.invalid && !caretInForeign(caretContext) && holdsBlock(root)) args.invalid = true;
                        // The parser of TinyMCE also sets that flag itself, as for a link that goes in at a caret in a
                        // link of svg. So at a caret in an element of svg or MathML, an insert is always valid.
                        if (args && args.insert && args.context && caretInForeign(caretContext)) args.invalid = false;
                        return root;
                    };
                    // The serializer of TinyMCE writes a line feed before and after some elements,
                    // such as a div element (the indent_before and indent_after settings). A pre
                    // and a code element keep each line feed, and the second set of rules keeps
                    // such an element there. So each save added lines to that element.
                    // - The editor puts a wbr element with its mark before and after each such
                    //   element in a pre or code element. It does so before the serializer writes
                    //   the markup. The line feed of the serializer is then beside a mark, and each
                    //   mark goes from the markup with that line feed.
                    // - The marks stand directly beside the tags of their element. So a line feed
                    //   that the author wrote there stays.
                    // - An svg or math element gets the same marks. There, the serializer wrote a
                    //   line feed before and after a title or style element. A second save made a
                    //   space of the first one.
                    // - A result as a tree has no line feed of the serializer, and gets no mark.
                    var indentStart = paragraph_mark, indentEnd = paragraph_mark + '-end';
                    var indentMarks = new RegExp('<wbr data-cama-indent="' + indentStart + '" ?/?>\\n?|\\n?<wbr data-cama-indent="' + indentEnd + '" ?/?>', 'g');
                    var indentMarkOf = function (node) {
                        return node && node.name === 'wbr' ? node.attr('data-cama-indent') : undefined;
                    };
                    var indentMark = function (value) {
                        var mark = new tinymce.html.Node('wbr', 1);
                        mark.shortEnded = true;
                        mark.attr('data-cama-indent', value);
                        return mark;
                    };
                    editor.serializer.addNodeFilter('pre,code,svg,math', function (nodes, name, args) {
                        if (args.format === 'tree' || !editor.settings.indent) return;
                        var before = tinymce.makeMap(editor.settings.indent_before || ''), after = tinymce.makeMap(editor.settings.indent_after || '');
                        for (var i = 0; i < nodes.length; i++) {
                            var root = nodes[i], node = root.firstChild;
                            while (node) {
                                if (node.type === 1 && !node.camaIndent) {
                                    node.camaIndent = true;
                                    if (before[node.name]) node.parent.insert(indentMark(indentStart), node, true);
                                    if (after[node.name]) node.parent.insert(indentMark(indentEnd), node);
                                }
                                if (node.firstChild) { node = node.firstChild; continue; }
                                while (node !== root && !node.next) node = node.parent;
                                if (node === root) break;
                                node = node.next;
                            }
                        }
                    });
                    // A script, style or title element beside a text or an inline element gets the
                    // same marks at that side (showsNoContent). Beside a block, the line feed stays.
                    editor.serializer.addNodeFilter('script,style,title', function (nodes, name, args) {
                        if (args.format === 'tree' || !editor.settings.indent) return;
                        var before = tinymce.makeMap(editor.settings.indent_before || ''), after = tinymce.makeMap(editor.settings.indent_after || '');
                        // The node at that side that decides. Another element that shows nothing
                        // does not, and a mark of such an element does not. An insert can leave white space
                        // alone there. That does not decide either, because the next read removes it. Else
                        // the second save stored another line feed. Null for a last br element with no
                        // attribute, which TinyMCE removes after this filter.
                        // - Each node that the walk passes keeps the answer for this call of the filter. Else
                        //   a save of thousands of such elements took seconds.
                        var beside = function (node, next) {
                            var key = next ? 'camaAfter' : 'camaBefore', passed = [], sibling = node;
                            var known = function () { return !!sibling && !!sibling[key] && sibling[key].nodes === nodes; };
                            while (sibling && !known() && (sibling === node || blank(sibling) ||
                                (sibling.type === 1 && (showsNoContent.test(sibling.name) || indentMarkOf(sibling) !== undefined)))) {
                                passed.push(sibling);
                                sibling = next ? sibling.next : sibling.prev;
                            }
                            if (known()) sibling = sibling[key].decides;
                            for (var p = 0; p < passed.length; p++) passed[p][key] = { nodes: nodes, decides: sibling };
                            return next && sibling && sibling.name === 'br' && !sibling.next && !hasAttribute(sibling) ? null : sibling;
                        };
                        // True when no line feed of another element stands at that side.
                        var inline = function (node, sibling, map) {
                            if (sibling) return sibling.type !== 1 || !map[sibling.name];
                            return !!node.parent.parent && !before[node.parent.name];
                        };
                        // TinyMCE moves a loose text out of a table element. The comment for the space beside it
                        // (spaceMark) can then stand directly beside a block. The serializer wrote a line feed at
                        // each side of that comment. True for such a comment beside the element.
                        var loose = function (node, sibling, next) {
                            var near = next ? node.next : node.prev;
                            return !!sibling && near.type === 8 && near.value === spaceMark && (next ? near.next : near.prev) === sibling;
                        };
                        for (var i = 0; i < nodes.length; i++) {
                            var node = nodes[i], up = node.parent;
                            while (up && !/^(pre|code|svg|math)$/.test(up.name)) up = up.parent;
                            if (up || !node.parent || node.camaIndent) continue;
                            node.camaIndent = true;
                            var sideBefore = beside(node, false), sideAfter = beside(node, true);
                            var none = inline(node, sideBefore, after) || loose(node, sideBefore, false);
                            // At the next read, TinyMCE keeps a line feed between such an element and a
                            // title element as a space.
                            if (name === 'title' && node.prev) none = none || inline(node, sideAfter, before);
                            if (before[name] && none) node.parent.insert(indentMark(indentStart), node, true);
                            if (after[name] && (inline(node, sideAfter, before) || loose(node, sideAfter, true))) node.parent.insert(indentMark(indentEnd), node);
                        }
                    });
                    // The name that the serializer gets for an attribute of the document, or null
                    // for the same name. A media placeholder from another editor has the mark of
                    // that editor in a data-mce-p- name. TinyMCE makes an attribute of each such
                    // name, so there the name gets the mark of this editor. A name of that form
                    // in another place stays as it is.
                    var placeholderName = /^data-mce-p-data-cama-name-[0-9a-z]+((?:-[0-9a-f]+)+)$/;
                    var nameForSerializer = function (name, placeholder) {
                        if (!plainName.test(name)) return carried(name);
                        if (name !== typeText && name.indexOf(typeText) >= 0) return name.split(typeText).join(typeMask);
                        var other = placeholder && name.indexOf('data-mce-p-' + ownStart) !== 0 && placeholderName.exec(name);
                        return other && writtenName(other[1]) ? 'data-mce-p-' + nameStart + paragraph_mark + other[1] : null;
                    };
                    var lastBreak = function (element) { return element.nodeName === 'BR' && domHasAttribute(element); };
                    // The names of the attributes. For a tag with thousands of attributes, Chrome takes long to
                    // make a node of each one. Internet Explorer has no getAttributeNames method.
                    var attributeNamesOf = function (element) {
                        var read = Element.prototype.getAttributeNames;
                        return read ? read.call(element) : [].map.call(attributesOf(element), function (attribute) { return attribute.name; });
                    };
                    // True when the serializer must get another name or another value for an
                    // attribute of the element. An element with a data-mce-type attribute is an
                    // element of TinyMCE, and keeps each "data-mce-type" text. "typed" is false when the
                    // markup of the document has no such text. Then the test reads no value.
                    var otherNames = function (element, typed) {
                        var attributes = attributesOf(element), placeholder = !!attributes.getNamedItem('data-mce-object');
                        var masks = typed && !attributes.getNamedItem(typeText), names = attributeNamesOf(element);
                        for (var a = 0; a < names.length; a++) {
                            if (nameForSerializer(names[a], placeholder) !== null) return true;
                            if (!masks) continue;
                            // For an HTML element, getAttribute reads the name in lower case. A script can give
                            // such an element a name with a capital letter, so that value comes from its node.
                            var value = /[A-Z]/.test(names[a]) ? null : attributeOf(element, names[a]);
                            if (value === null) value = attributes[a].value;
                            if (value.indexOf(typeText) >= 0) return true;
                        }
                        return false;
                    };
                    // The href and src attributes of the element that the serializer writes with
                    // an empty value. TinyMCE keeps the value to write in a data-mce- attribute.
                    var emptyUrls = function (element) {
                        var attributes = attributesOf(element), found = [];
                        if (attributes.getNamedItem(typeText)) return found;
                        for (var u = 0; u < 2; u++) {
                            var name = u ? 'src' : 'href', written = attributes.getNamedItem(name), kept = attributes.getNamedItem('data-mce-' + name);
                            if (written && (kept || written).value === '') found.push(name);
                        }
                        return found;
                    };
                    // The node and each element in it. A template element keeps its children in a
                    // fragment of its own, and the markup of the document holds them.
                    var elementsOf = function (node) {
                        var found = [];
                        found.hosts = [];
                        var add = function (element) {
                            found.push(element);
                            if (element.nodeName !== 'TEMPLATE' || !element.content) return;
                            found.hosts.push(element);
                            var kept = element.content.querySelectorAll('*');
                            for (var k = 0; k < kept.length; k++) add(kept[k]);
                        };
                        add(node);
                        var inside = node.querySelectorAll('*');
                        for (var e = 0; e < inside.length; e++) add(inside[e]);
                        return found;
                    };
                    // The parent of a node. For a node directly in the content of a template
                    // element, the answer is that template element.
                    var upOf = function (node, hosts) {
                        var up = parentOf(node);
                        for (var h = 0; up && up.nodeType === 11 && hosts && h < hosts.length; h++) if (hosts[h].content === up) return hosts[h];
                        return up;
                    };
                    // True for a block in a pre or code element that has white space directly
                    // before it (spaceMark). The search for the pre or code element ends at root.
                    var afterSpace = function (element, root, hosts) {
                        var before = previousOf(element);
                        // An insert of TinyMCE can leave an empty text node after the white space.
                        while (before && before.nodeType === 3 && before.nodeValue === '') before = previousOf(before);
                        if (!before || before.nodeType !== 3 || !/[ \t\r\n]$/.test(before.nodeValue)) return false;
                        if (!tinymceBlock(String(element.nodeName).toLowerCase())) return false;
                        for (var up = upOf(element, hosts); up && up.nodeType === 1; up = up === root ? null : upOf(up, hosts)) {
                            if (up.nodeName === 'PRE' || up.nodeName === 'CODE') return true;
                        }
                        return false;
                    };
                    // True for an outer white-space element that holds an inner one (shield). The
                    // search for an outer element ends at root. An element with raw text holds
                    // no element.
                    var outerWhiteSpace = function (element, root, selector) {
                        var whiteSpace = editor.schema.getWhiteSpaceElements(), special = editor.schema.getSpecialElements();
                        var holds = function (candidate) {
                            var name = String(candidate.nodeName).toLowerCase();
                            return hasOwn(whiteSpace, name) && !hasOwn(special, name);
                        };
                        if (!selector || !holds(element)) return false;
                        for (var up = element === root ? null : parentOf(element); up && up.nodeType === 1; up = up === root ? null : parentOf(up)) {
                            if (holds(up)) return false;
                        }
                        return !!Element.prototype.querySelector.call(element, selector);
                    };
                    // Writes each group of white space in the text of the element as a text with
                    // the mark. The text of an element with raw text stays as it is.
                    var shieldTexts = function (element) {
                        var special = editor.schema.getSpecialElements(), open = [element];
                        while (open.length) {
                            var nodes = childrenOf(open.pop());
                            for (var c = 0; c < nodes.length; c++) {
                                var child = nodes[c];
                                if (child.nodeType === 3) {
                                    if (/[ \t\r\n]/.test(child.nodeValue)) child.nodeValue = child.nodeValue.replace(whiteSpaceGroup, shield);
                                } else if (child.nodeType === 1 && !hasOwn(special, String(child.nodeName).toLowerCase())) {
                                    open.push(child);
                                }
                            }
                        }
                    };
                    // After the Enter key, TinyMCE copies the format elements of the caret into
                    // the new block, with their attributes. The copy holds only a br element of
                    // TinyMCE, which shows the empty line in the editor. The editor of a
                    // trusted role keeps an element with an attribute, so a save stored that
                    // copy with no content. A page shows no empty line for such a paragraph.
                    // - In the copy for the serializer, the br element of TinyMCE takes the place
                    //   of such a format element. The block is then empty. For another role,
                    //   TinyMCE gives that result only for a kind that it removes when empty.
                    // - An element that the author wrote with no content holds no such br
                    //   element, and stays.
                    var onlyPlaceholder = function (element) {
                        for (var inner = element; ; inner = inner.firstChild) {
                            var first = inner.firstChild;
                            if (!first || first !== inner.lastChild || first.nodeType !== 1 || editor.dom.isBlock(inner)) return false;
                            if (first.nodeName === 'BR') return Element.prototype.getAttribute.call(first, 'data-mce-bogus') === '1';
                        }
                    };
                    // True for an element that the serializer gets under another name (carriedTag).
                    var otherTag = function (element) {
                        var name = lowerCase(nodeNameOf(element));
                        return shorterName.test(name) || (name === 'font' && element.namespaceURI !== 'http://www.w3.org/1999/xhtml');
                    };
                    var forTheSerializer = function (node) {
                        if (!node || node.nodeType !== 1) return node;
                        var all = elementsOf(node), changed = [], typed = String(node.outerHTML).indexOf(typeText) >= 0, i, a;
                        // No selector when the node holds no white-space element.
                        var selector = whiteSpaceSelector();
                        // querySelector does not read the content of a template element. The list
                        // of elementsOf holds the elements of that content too.
                        for (i = 1; selector && i < all.length && !Element.prototype.matches.call(all[i], selector); i++);
                        if (i >= all.length) selector = '';
                        // The white space before and after each element that shows nothing.
                        var spaceBefore = {}, spaceAfter = {}, known = {};
                        for (i = 1; i < all.length; i++) spaceBefore[i] = spaceBeside(all[i], false, node, known);
                        for (i = all.length - 1, known = {}; i > 0; i--) spaceAfter[i] = spaceBeside(all[i], true, node, known);
                        for (i = 0; i < all.length; i++) {
                            if (lastBreak(all[i]) || otherNames(all[i], typed) || emptyUrls(all[i]).length || (i > 0 && afterSpace(all[i], node, all.hosts)) ||
                                (i > 0 && onlyPlaceholder(all[i])) || spaceBefore[i] || spaceAfter[i] ||
                                outerWhiteSpace(all[i], node, selector) || (i > 0 && otherTag(all[i]))) changed.push(i);
                        }
                        if (!changed.length) return node;
                        // The page gives the document for the copy, as for TinyMCE. An img element
                        // with the name "implementation" in the content stands for that property
                        // of the document of the editor.
                        var inert = document.implementation.createHTMLDocument('');
                        var copy = inert.importNode(node, true), copies = elementsOf(copy);
                        for (i = 0; i < changed.length; i++) {
                            var written = all[changed[i]], copied = copies[changed[i]];
                            if (changed[i] > 0 && onlyPlaceholder(written)) {
                                var placeholderBreak = Element.prototype.querySelector.call(copied, 'br');
                                // An inner format element went with the element around it.
                                if (placeholderBreak) Node.prototype.replaceChild.call(parentOf(copied), placeholderBreak, copied);
                                continue;
                            }
                            if (otherNames(written, typed)) {
                                // The code puts each attribute in again, so that the sequence stays.
                                var map = attributesOf(copied), attributes = [].slice.call(map);
                                var placeholder = !!map.getNamedItem('data-mce-object'), masks = !map.getNamedItem(typeText);
                                for (a = 0; a < attributes.length; a++) map.removeNamedItem(attributes[a].name);
                                for (a = 0; a < attributes.length; a++) {
                                    var name = masks || !plainName.test(attributes[a].name) ? nameForSerializer(attributes[a].name, placeholder) : null;
                                    var renamed = attributes[a];
                                    if (name !== null) {
                                        renamed = inert.createAttribute(name);
                                        renamed.value = attributes[a].value;
                                    }
                                    if (masks && renamed.value.indexOf(typeText) >= 0) renamed.value = renamed.value.split(typeText).join(typeMask);
                                    map.setNamedItem(renamed);
                                }
                            }
                            var urls = emptyUrls(written);
                            for (a = 0; a < urls.length; a++) {
                                Element.prototype.setAttribute.call(copied, urls[a], emptyUrl);
                                Element.prototype.setAttribute.call(copied, 'data-mce-' + urls[a], emptyUrl);
                            }
                            // The anchor plugin of TinyMCE gives an empty named anchor a
                            // contenteditable attribute, and removes it at a save. Such an anchor
                            // is an a element with an id or a name attribute, no href value and no
                            // content. The mark gives the copy an href value, so that plugin left
                            // its attribute in the content.
                            if (urls.indexOf('href') >= 0 && copied.nodeName === 'A' && !copied.firstChild &&
                                (Element.prototype.getAttribute.call(copied, 'id') || Element.prototype.getAttribute.call(copied, 'name'))) {
                                Element.prototype.removeAttribute.call(copied, 'contenteditable');
                            }
                            if (changed[i] > 0 && (afterSpace(written, node, all.hosts) || spaceBefore[changed[i]])) {
                                Node.prototype.insertBefore.call(parentOf(copied), inert.createComment(spaceMark), copied);
                            }
                            if (spaceAfter[changed[i]]) {
                                Node.prototype.insertBefore.call(parentOf(copied), inert.createComment(spaceMark), copied.nextSibling);
                            }
                            if (outerWhiteSpace(written, node, selector)) shieldTexts(copied);
                            if (changed[i] > 0 && lastBreak(written)) markAfterBreak(copied);
                        }
                        // An element whose name TinyMCE reads in another way gets its other name
                        // (carriedTag). The new element takes the attributes and the children.
                        for (i = changed.length - 1; i > 0 || (i === 0 && changed[0] > 0); i--) {
                            var named = copies[changed[i]], itsName = lowerCase(nodeNameOf(named));
                            // The br element of TinyMCE took the place of some elements (above). Such an
                            // element is in no parent.
                            if (!otherTag(named) || !parentOf(named)) continue;
                            var other = inert.createElement(carriedTag(itsName)), held = [].slice.call(attributesOf(named));
                            for (a = 0; a < held.length; a++) attributesOf(other).setNamedItem(held[a].cloneNode());
                            while (named.firstChild) Node.prototype.appendChild.call(other, named.firstChild);
                            Node.prototype.replaceChild.call(parentOf(named), other, named);
                        }
                        return copy;
                    };
                    var asWritten = function (result) {
                        result = dropBreakMarks(result);
                        if (typeof result === 'string') return restoreNames(result.replace(indentMarks, '').split(spaceComment).join(''));
                        dropMarks(result);
                        restoreTree(result);
                        return result;
                    };
                    editor.serializer.serialize = function (node) {
                        var serializer = this, given = [].slice.call(arguments);
                        given[0] = copyForSerializer(node, forTheSerializer);
                        return asWritten(withRules({}, function () { return serializeAsTinymce.apply(serializer, given); }));
                    };
                    // The time of an insert at the caret. Each insert has a time of its own: a
                    // listener of an insert can start another insert. The timer ends the time
                    // when the command stops with an error and gives no ExecCommand event.
                    // - Only the insert of the paste ends the time of that paste. An insert of a
                    //   later paste listener is another command of that time.
                    // - The timer takes only its own insert out of the list. So an insert that
                    //   stopped with an error does not stay after a later insert stopped too.
                    editor.on('BeforeExecCommand', function (e) {
                        if (String(e.command).toLowerCase() !== 'mceinsertcontent') { suspendPasteParse(); return; }
                        var ofPaste = !!(e.value && e.value.paste === true);
                        if (ofPaste) endPasteParse(); else suspendPasteParse();
                        var started = insert = { outer: insert, paste: ofPaste };
                        tinymce.util.Delay.setEditorTimeout(editor, function () {
                            if (insert === started) { insert = started.outer; return; }
                            for (var inner = insert; inner; inner = inner.outer) {
                                if (inner.outer === started) { inner.outer = started.outer; return; }
                            }
                        }, 0);
                    });
                    editor.on('ExecCommand', function (e) {
                        if (String(e.command).toLowerCase() !== 'mceinsertcontent') resumePasteParse();
                        else if (insert) {
                            if (!insert.paste) resumePasteParse();
                            insert = insert.outer;
                        }
                    });
                    // After an insert, TinyMCE empties the block of the caret when that block has
                    // no content. It removes the block when the caret can go to a later place. For
                    // the time of an insert, a block that holds an element with an attribute of the
                    // content has content (ofContent).
                    var domIsEmpty = editor.dom.isEmpty;
                    editor.dom.isEmpty = function (node) {
                        if (insert && node && node.nodeType === 1) {
                            var inside = Element.prototype.getElementsByTagName.call(node, '*');
                            for (var e = 0; e < inside.length; e++) {
                                if (domHasAttribute(inside[e])) return false;
                                // A template element keeps its children in a fragment of its own.
                                if (inside[e].nodeName === 'TEMPLATE' && inside[e].content && inside[e].content.firstChild) return false;
                            }
                        }
                        return domIsEmpty.apply(this, arguments);
                    };
                    // TinyMCE marks each element of an insert with a data-mce-fragment attribute, and
                    // takes the marks off the document after the insert. It does not read the
                    // content of a template element there. So a save stored the mark of each element
                    // of that content. The editor takes those marks off.
                    editor.on('SetContent', function (e) {
                        if (!e.selection) return;
                        var hosts = [].slice.call(Element.prototype.querySelectorAll.call(editor.getBody(), 'template'));
                        while (hosts.length) {
                            var held = hosts.pop().content;
                            if (!held) continue;
                            var marked = held.querySelectorAll('[data-mce-fragment]');
                            for (var m = 0; m < marked.length; m++) Element.prototype.removeAttribute.call(marked[m], 'data-mce-fragment');
                            hosts = hosts.concat([].slice.call(held.querySelectorAll('template')));
                        }
                    });
                    // TinyMCE cannot take a format off a format element that holds a block, such as
                    // a strong element around a p element. The command stopped with an error after
                    // it cut the paragraph and removed the element. An undo did not put them back.
                    // - When the remove or the toggle method of the formatter stops with an error,
                    //   the editor puts the content and the selection back. The author gets a
                    //   message. The copy of the content is in a document with no window.
                    // - An error of a listener of the NodeChange event goes to the caller as
                    //   before. So does an error of a call that changed no content.
                    // The message of a format command that stopped with an error, and the open
                    // notification with that message. A second error shows no second notification.
                    var formatFailed = 'The editor cannot do this format here. The content did not change.', failedNote = null;
                    var putsBackAfterAnError = function (method) {
                        var act = editor.formatter[method];
                        editor.formatter[method] = function () {
                            var body = editor.getBody(), range = editor.selection.getRng();
                            // The indexes of the node from the body, or null for a node outside the
                            // body. They are the same in the copy.
                            var placeOf = function (node) {
                                var place = [];
                                for (; node !== body; node = node.parentNode) {
                                    if (!node || !node.parentNode) return null;
                                    place.unshift([].indexOf.call(childrenOf(node.parentNode), node));
                                }
                                return place;
                            };
                            var nodeAt = function (place) {
                                var node = body;
                                for (var i = 0; i < place.length; i++) node = childrenOf(node)[place[i]];
                                return node;
                            };
                            var copy = document.implementation.createHTMLDocument('').importNode(body, true);
                            var startNode = range.startContainer, start = placeOf(startNode), startOffset = range.startOffset;
                            var endNode = range.endContainer, end = placeOf(endNode), endOffset = range.endOffset;
                            var own = Object.prototype.hasOwnProperty.call(editor, 'nodeChanged'), fire = editor.nodeChanged;
                            var fired = false;
                            editor.nodeChanged = function () {
                                fired = true;
                                return fire.apply(this, arguments);
                            };
                            try {
                                return act.apply(this, arguments);
                            } catch (error) {
                                if (fired || copy.innerHTML === body.innerHTML) throw error;
                                var live = [].slice.call(childrenOf(body)), saved = [].slice.call(childrenOf(copy)), head = 0, tail = 0;
                                var same = function (a, b) { return Node.prototype.isEqualNode.call(a, b); };
                                while (head < live.length && head < saved.length && same(live[head], saved[head])) head++;
                                while (tail < live.length - head && tail < saved.length - head &&
                                       same(live[live.length - 1 - tail], saved[saved.length - 1 - tail])) tail++;
                                var next = live[live.length - tail] || null;
                                for (var l = head; l < live.length - tail; l++) body.removeChild(live[l]);
                                for (var s = head; s < saved.length - tail; s++) body.insertBefore(saved[s], next);
                                // A node outside the body is the same node as before the command.
                                var before = editor.dom.createRng();
                                before.setStart(start ? nodeAt(start) : startNode, startOffset);
                                before.setEnd(end ? nodeAt(end) : endNode, endOffset);
                                editor.selection.setRng(before);
                                if (window.console) console.error(error);
                                // The author gets a message too. A theme with no notification
                                // manager shows none.
                                if (!failedNote && editor.notificationManager && editor.notificationManager.open) {
                                    var failed = typeof I18n === 'function' ? I18n('editor.format_failed', formatFailed) : formatFailed;
                                    // TinyMCE shows the text as markup, and gives the same text to a
                                    // screen reader as text. So only "&", "<" and ">" become character
                                    // references, and a quote of a translation stays as it is.
                                    var asMarkup = failed.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
                                    failedNote = editor.notificationManager.open({ text: asMarkup, type: 'warning', timeout: 8000 });
                                    if (failedNote && failedNote.on) failedNote.on('close', function () { failedNote = null; });
                                    else failedNote = null;
                                }
                                editor.nodeChanged();
                            } finally {
                                if (own) editor.nodeChanged = fire; else delete editor.nodeChanged;
                            }
                        };
                    };
                    putsBackAfterAnError('remove');
                    putsBackAfterAnError('toggle');
                });
            }

            // The markup of a paste as the PastePreProcess event gives it. This listener runs first,
            // before the other listeners of that event: those of TinyMCE, of the page and of a plugin.
            // In Chrome, such a listener of the paste plugin removes each style attribute of a paste
            // from another page. The keep choice of the dialog box inserts this markup. Chrome puts a
            // meta element with the charset before copied markup, and a kept paste stores that
            // element (intended).
            // - Two steps run before that event, so they also change a kept paste. The rule above
            //   removes the later attributes of a repeated name. The Word filter of the paste
            //   plugin removes each item of a paste with a mark of Word. Such a paste opens no
            //   dialog box.
            var pasteAsGiven = null;
            editor.on('PastePreProcess', function (e) { pasteAsGiven = e.content; }, true);
            // The paste listener gives the paste plugin markup that holds marks of the editor (below),
            // and the parse function of the editor takes them out. A plugin can put a paste into the
            // document with no parse. The table plugin does so for a table that goes into a table
            // cell. The marks then stayed in the document. So the insert of a paste gets its markup
            // without the marks, and the parse function writes them again.
            // - TinyMCE can read a tag as text, and a name of the author can hold a "<". In such a text, that
            //   name makes a tag of its own. So the markup gets the names of the author only when the parse
            //   function reads it in the same way with them. Else the names stay, and the parse function
            //   puts them back in its tree (restoreTree).
            // - A browser ignores one line feed directly after a pre start tag. So a line feed of the
            //   paste there (feedMark) becomes two line feeds.
            var feedsInMarkup = function (markup) {
                var parts = markup.split(feedMark), out = parts[0];
                for (var i = 1; i < parts.length; i++) {
                    // The toLowerCase method can change the length of a text, for example of U+0130.
                    var before = parts[i - 1], tagAt = before.replace(/<pre/gi, '<pre').lastIndexOf('<pre');
                    var directly = tagAt >= 0 && /^<pre(?:\s(?:"[^"]*"|'[^']*'|[^"'>])*)?>$/i.test(before.slice(tagAt));
                    out += (directly ? '\n\n' : '\n') + parts[i];
                }
                return out;
            };
            editor.on('BeforeSetContent', function (e) {
                if (e.selection !== true || e.paste !== true || typeof e.content !== 'string') return;
                var named = unmarkGroups(withoutComments(feedsInMarkup(e.content))), restored = restoreNames(named);
                e.content = restored === named || carryNames(restored) === carryNames(named) ? restored : named;
            }, true);

            // A paste brings markup from another page. The author did not write it and does not see it.
            // A pasted on* attribute ran in the document of the editor, which has the origin of the
            // admin page, and an admin save stored it. So a paste loses what can run a script. The
            // text-editor-paste-filter spec of OpenSpec lists the rules. Content that the author
            // writes does not change (the remedy rule in docs/security/permissions.md).
            // - The listener is added at PreInit, after the plugins add theirs. The filters of the paste
            //   plugin and the paste_preprocess setting of the page thus run first.
            // - The markup is parsed with a new schema and no validation. The schema of the editor reads
            //   the content of video, audio and object as raw text, and a browser reads it as markup.
            // - In media content, a paste keeps a link and a style element (intended).
            // - With a PastePostProcess listener of a page, an old browser writes "<" in an attribute
            //   value as it is. The filter does not guard against that (intended).
            // - Before the filter removes an item that can run code or hide markup, a dialog box shows
            //   each such item as text. The author pastes without the items, or cancels. A trusted
            //   role can also keep the paste as it came, with no paste filter (intended).
            editor.on('PreInit', function () {
                // Filters the markup of a paste. The result holds the new markup, or null when the
                // filter changed nothing. It also holds the text of each removed item that can run
                // code or hide markup, for the dialog box.
                var filterPaste = function (content, asGiven) {
                    var schema = endScriptsAsBrowser(new tinymce.html.Schema(editor.settings));
                    // The elements whose content is raw text for the editor and markup for a browser.
                    var special = schema.getSpecialElements(), editorSpecial = editor.schema.getSpecialElements();
                    var rawInEditor = [];
                    for (var tag in editorSpecial) if (!special[tag]) rawInEditor.push(tag);
                    // allow_script_urls: the parser keeps a script URL, so that the walk sees it and
                    // the markup is written again. Else the parser drops it, and the paste stays as it was.
                    // For a trusted role, an a element with an id or a name attribute keeps its
                    // content, as in the editor of that role.
                    var parser = new tinymce.html.DomParser({
                        validate: false, allow_script_urls: true,
                        allow_html_in_named_anchor: trusted && !!editor.settings.allow_html_in_named_anchor
                    }, schema);
                    var serializer = new tinymce.html.Serializer({ validate: false }, schema);
                    var parse = function (markup) { return parser.parse(markup, { forced_root_block: false, isRootContent: true }); };
                    // A paste into a pre element becomes lines, and keeps its white space
                    // (forPrePaste). The filter then reads those lines. A tag of a block is not
                    // in the lines. So the items for the dialog box come from a second call,
                    // which reads the paste as it came (asGiven).
                    var forPre = !asGiven && preOfSelection() ? forPrePaste(content, special) : null;
                    var asLines = forPre !== null && linesOfBlocks(content, special) !== null;
                    var root = parseForFilter(parse, forPre !== null ? forPre : content, special);
                    var urlAttribute = /^(src|href|data|background|formaction|poster|xlink:href|action)$/i;
                    // An SVG set or animate element puts the value of these attributes into another
                    // attribute, such as href.
                    var animationAttribute = /^(to|from|by|values)$/i;
                    // The parser can skip an element whose first attribute is data-mce-bogus="all", with
                    // its content, and the walk then does not see that content. The parser of the editor
                    // does not always skip the same element. So a paste with the text data-mce-bogus, in
                    // any form, is always written again.
                    var removed = [], unwrapped = [], changed = /data-mce-bogus/i.test(content);
                    // found: the removed items for the dialog box. Each one has the node from which the
                    // search for a removed element around it starts.
                    var found = [];
                    var remove = function (node, text, helperElement) {
                        if (node.camaRemoved) return;
                        node.camaRemoved = true;
                        removed.push(node);
                        found.push({ within: node.parent, text: text, helper: helperElement && node });
                    };
                    var scriptUrl = function (value) {
                        // As the parser of the editor reads a URL.
                        var url = String(value).replace(/[\s\x00-\x1F]+/g, '');
                        try { url = decodeURIComponent(url); } catch (ex) { url = unescape(url); }
                        return /((java|vb)script|mhtml):/i.test(url);
                    };
                    // A use element copies the elements of its target into the page, with their on*
                    // attributes. The target can be in the document of a data: URL.
                    var dataUrl = function (value) {
                        return /(^|;)data:/i.test(String(value).replace(/[\s\x00-\x1F]+/g, ''));
                    };
                    var metaRefresh = function (node) {
                        if (node.name !== 'meta' || !node.attributes) return false;
                        // Each copy: a browser uses the first of two http-equiv attributes.
                        for (var k = 0; k < node.attributes.length; k++) {
                            if (node.attributes[k].name === 'http-equiv' && /refresh/i.test(node.attributes[k].value)) return true;
                        }
                        return false;
                    };
                    // A helper element of an editor has a data-mce-bogus attribute with a value.
                    // Each copy: the value "all" in one copy is sufficient.
                    var helper = function (node) {
                        var marked = false;
                        for (var k = 0; k < node.attributes.length; k++) {
                            if (node.attributes[k].name !== 'data-mce-bogus' || !node.attributes[k].value) continue;
                            if (node.attributes[k].value === 'all') return 'all';
                            marked = true;
                        }
                        return marked;
                    };
                    var rawText = function (node) {
                        var text = '';
                        for (var child = node.firstChild; child; child = child.next) text += child.value || '';
                        return text;
                    };
                    // The start tag of an element, for the dialog box. Each value is the value that the
                    // parser of TinyMCE reads, with its character references decoded. The paste
                    // listener gives the filter the paste from sameReferences, so that value is the
                    // value that a browser reads. The walk keeps the start tag of an element before
                    // it removes an attribute, so that a removed element shows it.
                    var startTag = function (node) {
                        if (node.camaStartTag) return node.camaStartTag;
                        var text = '<' + node.name;
                        for (var k = 0; k < node.attributes.length; k++) text += ' ' + node.attributes[k].name + '="' + node.attributes[k].value + '"';
                        return text + '>';
                    };
                    // A placeholder of the media plugin holds most attributes of its media element in
                    // data-mce-p- attributes, and the content in data-mce-html. The markup of the
                    // element is parsed again, so the walk below reads all of it. The media element
                    // gets the first of two attributes with one name of its placeholder.
                    var placeholders = [];
                    // The first data-mce-object says if the element is a placeholder, and of what.
                    var firstObject = function (node) {
                        for (var k = 0; node.attributes && k < node.attributes.length; k++) {
                            if (node.attributes[k].name === 'data-mce-object') return node.attributes[k].value;
                        }
                    };
                    for (var placed = root.firstChild; placed; placed = placed.walk()) {
                        if (placed.type === 1 && /^(video|audio|object|embed|iframe)$/.test(firstObject(placed))) placeholders.push(placed);
                    }
                    for (var p = 0; p < placeholders.length; p++) {
                        var placeholder = placeholders[p];
                        keepFirstAttributes(placeholder);
                        var mediaName = placeholder.attr('data-mce-object');
                        var media = new tinymce.html.Node(mediaName, 1), endTag = '</' + mediaName + '>';
                        // The placeholder of an iframe is a span around a preview, which has the size.
                        var sized = /mce-preview-object/.test(placeholder.attr('class')) ? placeholder.firstChild : placeholder;
                        if (sized) keepFirstAttributes(sized);
                        if (mediaName !== 'audio' && sized) media.attr({ width: sized.attr('width'), height: sized.attr('height') });
                        media.attr('style', placeholder.attr('style'));
                        for (var a = 0; a < placeholder.attributes.length; a++) {
                            var stored = placeholder.attributes[a];
                            if (stored.name.indexOf('data-mce-p-') === 0 && stored.name.length > 11) media.attr(nameOf(stored.name.substr(11)), stored.value);
                        }
                        var markup = serializer.serialize(media);
                        if (placeholder.attr('data-mce-html') && mediaName !== 'embed') {
                            markup = markup.slice(0, -endTag.length) + unescape(placeholder.attr('data-mce-html')) + endTag;
                        }
                        var rebuilt = parse(carryNames(markup, special, 'texts'));
                        while (rebuilt.firstChild) placeholder.parent.insert(rebuilt.firstChild, placeholder, true);
                        placeholder.remove();
                        changed = true;
                    }
                    for (var node = root.firstChild; node; node = node.walk()) {
                        var marked = node.type === 1 && node.attributes && helper(node);
                        if (node.type === 4) {
                            remove(node, '<![CDATA[' + node.value + ']]>');
                        } else if (node.type === 7) {
                            remove(node, '<?' + node.name + (node.value ? ' ' + node.value : '') + '?>');
                        } else if (node.type === 8) {
                            // A mark of the editor is no item, and it stays for the paste plugin.
                            if (!editorComment(node.value)) remove(node, writtenComment(node));
                        } else if (node.name === 'script') {
                            remove(node, startTag(node) + rawText(node) + '</script>');
                        } else if (node.name === 'base' || metaRefresh(node)) {
                            remove(node, startTag(node));
                        } else if (node.type === 3 && node.parent.name !== 'script' &&
                                   special[node.parent.name] && node.value.indexOf('<') >= 0) {
                            // The serializer writes raw text as it is.
                            remove(node.parent, startTag(node.parent) + rawText(node.parent) + '</' + node.parent.name + '>');
                        } else if (marked === 'all' ||
                                   (marked && (special[node.name] || rawInEditor.indexOf(node.name) >= 0))) {
                            // As the parser of the editor: it removes this helper element with its
                            // content. An unwrap would write the raw text as markup.
                            remove(node, serializer.serialize(node), true);
                        } else if (marked) {
                            // As the parser of the editor: it keeps only the content.
                            unwrapped.push(node);
                        } else if (node.type === 1 && node.attributes) {
                            if (rawInEditor.indexOf(node.name) >= 0) changed = true;
                            // A browser uses the first of two attributes with one name. The filter removes
                            // the later ones first, so a later one cannot take the place of an unsafe one.
                            var count = node.attributes.length;
                            keepFirstAttributes(node);
                            if (node.attributes.length !== count) changed = true;
                            node.camaStartTag = startTag(node);
                            // One pass moves the attributes that stay to the front of the list, as in
                            // keepFirstAttributes.
                            var attributes = node.attributes, stay = 0;
                            for (var i = 0; i < attributes.length; i++) {
                                var name = attributes[i].name, value = attributes[i].value;
                                var useTarget = node.name === 'use' && /^(xlink:)?href$/i.test(name);
                                // An attribute of an editor. The editor writes some of them back
                                // under another name, such as data-mce-href as href.
                                var ofEditor = /^data-mce-/i.test(name);
                                var canRun = /^(on|srcdoc$)/i.test(name) ||
                                    ((ofEditor || urlAttribute.test(name) || animationAttribute.test(name)) && scriptUrl(value)) ||
                                    ((useTarget || animationAttribute.test(name)) && dataUrl(value));
                                if (!canRun && !ofEditor) { attributes[stay++] = attributes[i]; continue; }
                                delete attributes.map[name];
                                changed = true;
                                if (canRun) found.push({ within: node, text: '<' + node.name + ' ' + name + '="' + value + '">' });
                            }
                            attributes.length = stay;
                            // The parser of the paste plugin moves the content out of this element.
                            if (node.name === 'a' && node.firstChild && !node.attr('href') && carryAnchor(node)) changed = true;
                        }
                    }
                    // The text of a removed element shows the items inside it. A helper element of
                    // an editor is an item only when it holds an item.
                    var items = [];
                    for (var s = 0; s < found.length; s++) {
                        for (var around = found[s].within; around; around = around.parent) {
                            if (around.camaRemoved) around.camaHoldsItem = found[s].inside = true;
                        }
                    }
                    for (var t = 0; t < found.length; t++) {
                        if (!found[t].inside && (!found[t].helper || found[t].helper.camaHoldsItem)) items.push(unmarkGroups(restoreNames(found[t].text)));
                    }
                    if (asLines) items = filterPaste(content, true).items;
                    if (!changed && removed.length === 0 && unwrapped.length === 0) return { content: asLines && items.length ? forPre : null, items: items };
                    // Collect first: remove() unlinks a node, and a walk from an unlinked node stops.
                    for (var u = 0; u < unwrapped.length; u++) unwrapped[u].unwrap();
                    for (var j = 0; j < removed.length; j++) removed[j].remove();
                    return { content: serializer.serialize(root), items: items };
                };

                // The markup as the editor reads it at the insert. The paste plugin parses a paste
                // with the schema of the editor and removes each meta element.
                // - A true value of "plain" gives no text in the place of white space (markGaps).
                var asTheEditorReads = function (markup, plain) {
                    var parser = new tinymce.html.DomParser({}, editor.schema);
                    parser.addNodeFilter('meta', function (nodes) { for (var i = 0; i < nodes.length; i++) nodes[i].remove(); });
                    return unmarkGroups(new tinymce.html.Serializer({ validate: editor.settings.validate }, editor.schema)
                        .serialize(parser.parse(trusted ? markup : plain ? openTags(markup) : markGaps(openTags(markup), true, true), { forced_root_block: false, isRootContent: true })));
                };

                var label = function (key, english) { return typeof I18n === 'function' ? I18n('paste.' + key, english) : english; };
                var asking = false, chosen = null;

                // Pastes the filtered markup with the paste command, at the place of the first
                // paste. The listener below gives the markup to the second event of that command.
                // The paste plugin and each later paste listener then read it as any paste.
                var pasteChosen = function (markup, internal, range) {
                    editor.focus();
                    editor.selection.setRng(range);
                    chosen = markup;
                    try {
                        editor.execCommand('mceInsertClipboardContent', false, { content: markup, internal: internal });
                    } finally {
                        chosen = null;
                    }
                };

                // Inserts the paste as the PastePreProcess event gave it (pasteAsGiven), as content
                // at the place of the paste. No later filter of the paste plugin, of the page or of
                // a plugin changes it. The paste plugin removes each script URL, each meta element
                // and, in Chrome, each style attribute. Only a trusted role gets the keep button. A
                // kept handler can run in the editor, with the session of the user, before any save
                // scan. The code does not judge the kept markup: the choice is of the author
                // (intended).
                var insertAsItCame = function (markup, range) {
                    editor.focus();
                    editor.selection.setRng(range);
                    editor.insertContent(markup, { merge: editor.getParam('paste_merge_formats', true) });
                };

                // Shows each removed item as text, and asks the author what to paste.
                var ask = function (items, without, asItCame, internal) {
                    var range = editor.selection.getRng().cloneRange(), choice = null, canKeep = trusted;
                    var choose = function (name) { return function () { choice = name; dialog.close(); }; };
                    var html = '<p style="margin:0 0 10px;white-space:normal">' +
                        editor.dom.encode(label('intro', 'The paste holds these items. They can run code or hide other markup.') + ' ' +
                            (canKeep ? label('keep_hint', 'The keep button pastes all the markup as it is. Use it only if you know what each item does.') : label('no_keep_hint', 'Your role cannot keep them.'))) + '</p>';
                    for (var i = 0; i < items.length; i++) {
                        html += '<pre class="cama-paste-item" style="margin:0 0 6px;font-family:monospace;white-space:pre-wrap;overflow-wrap:anywhere">' + editor.dom.encode(items[i]) + '</pre>';
                    }
                    var buttons = [{ text: label('remove', 'Paste without them'), subtype: 'primary', classes: 'cama-paste-remove', onclick: choose('remove') }];
                    if (canKeep) buttons.push({ text: label('keep', 'Keep them'), classes: 'cama-paste-keep', onclick: choose('keep') });
                    buttons.push({ text: label('cancel', 'Cancel'), classes: 'cama-paste-cancel', onclick: choose('cancel') });
                    // The box of the items has a fixed size and scrolls. Else the window takes the
                    // width of the longest item.
                    var width = Math.min(640, Math.max(280, window.innerWidth - 40));
                    var height = Math.min(320, Math.max(160, window.innerHeight - 200));
                    // True when the editor inserts something of the filtered paste. The parser of
                    // TinyMCE stops with an error for some markup. The paste command then gets
                    // that markup, as for a paste with no dialog box.
                    var pastesSomething = function () {
                        try { return /[^\t\n\f\r ]/.test(asTheEditorReads(withoutComments(without))); } catch (error) { return true; }
                    };
                    var dialog = editor.windowManager.open({
                        title: label('title', 'Paste with code'),
                        width: width,
                        height: height,
                        html: '<div class="cama-paste-dialog" style="width:' + width + 'px;height:' + height + 'px;overflow:auto;padding:12px;box-sizing:border-box">' + html + '</div>',
                        buttons: buttons,
                        onclose: function () {
                            asking = false;
                            // The timer does not run for an editor that the page removed. When the
                            // filtered paste holds nothing that the editor inserts, the default choice
                            // runs no paste, and a selected text stays (intended). The paste plugin
                            // removes each meta element, and Chrome puts one before copied markup.
                            if (choice === 'keep') {
                                tinymce.util.Delay.setEditorTimeout(editor, function () { insertAsItCame(asItCame, range); }, 0);
                            } else if (choice === 'remove' && without && pastesSomething()) {
                                tinymce.util.Delay.setEditorTimeout(editor, function () { pasteChosen(without, internal, range); }, 0);
                            }
                        }
                    });
                    // The flag says that a dialog box is open. A dialog box that cannot open sets
                    // no flag, for example with a theme that has no window manager. Else the
                    // editor refused each later paste.
                    asking = true;
                };

                // A browser ignores one line feed directly after the start tag of a pre element. Without this
                // function, a paste lost another line feed there.
                // - The paste filter removes a part such as a comment. The parser of the paste plugin removes
                //   an element with no content of some kinds, such as a b element. A line feed after such a
                //   part then stands directly after the start tag. So a text of the editor takes the place
                //   of that line feed before the filter reads the paste (feedMark). The insert puts the line
                //   feed back, and adds the one that a browser ignores (feedsInMarkup).
                // - A browser also ignores a reference such as "&#10;" at that place. The code for the place
                //   reads only a plain line feed (lineFeedForBrowser). So the reference becomes a plain one.
                var firstLinesOfPaste = function (markup) {
                    var rawText = editor.schema.getSpecialElements(), source = markup + '>', out = '', index = 0, from = 0, match;
                    // The state is 1 directly after a pre start tag, and 2 after a later tag with no text
                    // before it. It is also 2 after each tag of a block in a pre element. For a role that is
                    // not trusted, the parser of TinyMCE ends the pre element there. Else the state is 0.
                    var state = 0, depth = 0;
                    var lineFeed = /^(?:\r\n?|\n|&#0*10(?![0-9]);?|&#[xX]0*[aA](?![0-9a-fA-F]);?|&NewLine;)/;
                    var textTo = function (to) {
                        if (!state || from >= to) return;
                        var feed = lineFeed.exec(startOfText(markup, from)), next = feed ? from + feed[0].length : to;
                        if (feed) {
                            out += markup.slice(index, from) + (state === 1 ? '\n' : feedMark);
                            index = next;
                        }
                        // The text can hold only the line feed that a browser ignores.
                        if (!feed || state === 2 || next < to) state = 0;
                    };
                    markupToken.lastIndex = 0;
                    while ((match = markupToken.exec(source))) {
                        var tag = match[0], end = match.index + tag.length, name = match[1] ? match[1].toLowerCase() : '';
                        // As the parser: a token that needs the added ">" is text.
                        if (end > markup.length) break;
                        textTo(match.index);
                        var isEnd = tag.charAt(1) === '/', element = isEnd ? tag.slice(2, -1).toLowerCase() : name;
                        if (element === 'pre') {
                            depth = Math.max(0, depth + (isEnd ? -1 : 1));
                            state = !isEnd ? 1 : depth ? 2 : 0;
                        } else if (state || (depth && element && tinymceBlock(element))) state = 2;
                        var endTag = name && hasOwn(rawText, name) && rawText[name];
                        if (isEndPattern(endTag)) {
                            // The text of a textarea element is raw, and a browser ignores its first line feed too.
                            var first = name === 'textarea' && lineFeed.exec(startOfText(markup, end));
                            if (first) {
                                out += markup.slice(index, end) + '\n';
                                index = end + first[0].length;
                            }
                            endTag.lastIndex = end;
                            var closed = endTag.exec(markup);
                            end = markupToken.lastIndex = closed ? closed.index + closed[0].length : markup.length;
                        }
                        from = end;
                    }
                    textTo(markup.length);
                    return index ? out + markup.slice(index) : markup;
                };
                // With a PastePostProcess listener of a page or a plugin, the paste plugin puts a
                // paste into a document of its own. It reads the markup back from that document. A
                // browser ignores one line feed directly after the start tag of a pre or textarea
                // element. So such a paste lost one line feed at the start of that element. That
                // line feed was an empty first line, or the one line feed that a browser ignores.
                // - For such a paste, one more line feed goes directly after each such start tag
                //   that a line feed follows (lineFeedForBrowser). The markup that the paste plugin
                //   reads back then holds the line feeds of the paste.
                // - A paste with no such listener does not go through that document, and stays.
                var forPasteDocument = function (markup) {
                    return editor.hasEventListeners('PastePostProcess') ? lineFeedForBrowser(pasteWithBlocks(markup)) : markup;
                };

                // The paste plugin writes a paste of plain text as markup: a br element for each
                // line feed, and a block for each empty line. The parser of TinyMCE then removes
                // the indent of each line. In a pre element, each line feed and each indent is
                // content. So a paste of plain text with the caret in a pre element goes in as
                // text.
                // - The paste plugin gives no sign of a paste of plain text. So the listener reads
                //   the form that the plugin gives such a paste: text, br elements and the blocks
                //   of forced_root_block, with no other tag. The plugin writes each "<" of the
                //   text as a character reference.
                // - The text goes into the document with no parser, in one undo level.
                // The text of a paste that has that form, with its line feeds. Else null.
                var plainTextOf = function (content) {
                    var block = editor.settings.forced_root_block, attributes = editor.settings.forced_root_block_attrs;
                    var text = String(content), lineBreak = '<br>';
                    if (block) {
                        var open = '<' + block, close = '</' + block + '>', pairs = [];
                        if (attributes && typeof attributes === 'object') {
                            for (var name in attributes) {
                                if (Object.prototype.hasOwnProperty.call(attributes, name)) {
                                    pairs.push(name + '="' + tinymce.html.Entities.encodeAllRaw(attributes[name]) + '"');
                                }
                            }
                        }
                        open += (pairs.length ? ' ' + pairs.join(' ') : '') + '>';
                        if (text.indexOf(open) === 0 && text.slice(-close.length) === close) {
                            text = text.slice(open.length, text.length - close.length).split(close + open).join('\n\n');
                        }
                        lineBreak = '<br />';
                    }
                    text = text.split(lineBreak).join('\n');
                    return text.indexOf('<') < 0 ? text : null;
                };
                // After this listener, the paste plugin parses a paste with a parser of its own, with
                // no element around the markup. So a paste into a pre element gets its lines and
                // its white-space texts here (forPrePaste). For a role that is not trusted, each
                // other paste gets the texts of markInPre. Else that parser makes one space of each
                // group of white space after a code element in a pasted pre element.
                var forPreElement = function (markup) {
                    var inPre = preOfSelection(), marked = inPre ? forPrePaste(markup) : (trusted ? null : markInPre(markup));
                    if (marked !== null) markup = marked;
                    return inPre ? markup : markGaps(markup, true);
                };
                var pasteTextInPre = function (text) {
                    editor.undoManager.transact(function () {
                        editor.selection.setContent(text, { format: 'raw' });
                        // That call does not scroll. So the editor scrolls to an element at the
                        // caret, as an insert of TinyMCE does, and then removes that element.
                        var range = editor.selection.getRng(), marker = editor.dom.create('span', { 'data-mce-type': 'bookmark' });
                        range.insertNode(marker);
                        editor.selection.scrollIntoView(marker);
                        range.setStartBefore(marker);
                        range.collapse(true);
                        editor.dom.remove(marker);
                        editor.selection.setRng(range);
                    });
                    editor.nodeChanged();
                };

                editor.on('PastePreProcess', function (e) {
                    if (chosen !== null) { e.content = forPasteDocument(forPreElement(carryNames(chosen, null, true, !!preOfSelection(), sidesOfCaret()))); beforePasteParse(); return; }
                    if (!asking && !e.internal && !e.isDefaultPrevented() && preOfSelection()) {
                        var lines = plainTextOf(e.content);
                        if (lines !== null) {
                            e.preventDefault();
                            pasteTextInPre(lines);
                            return;
                        }
                    }
                    // TinyMCE calls each later paste listener, also for a paste that the editor
                    // does not insert. So each paste is filtered first. The filter and the paste
                    // plugin get the paste from sameReferences. So each of them reads each
                    // character reference as a browser reads it. The list of the dialog box shows
                    // the value that a kept paste holds.
                    // For a trusted role, the filter and the paste plugin get the elements that a browser
                    // makes of the paste (asBrowserReads). The list then shows these elements.
                    //
                    // At a caret in an element of svg or MathML, a browser reads markup with the rules of that
                    // element. So for a trusted role, the browser reads the paste in the elements around the caret
                    // (caretContext), as it reads an insert. A "/" at the end of a start tag then ends an element
                    // of svg there.
                    var asItCame = e.content, asBrowser, outer = caretContext;
                    caretContext = trusted ? sidesOfCaret().context : null;
                    try { asBrowser = asBrowserReads(sameReferences(asItCame), true); } finally { caretContext = outer; }
                    if (!preOfSelection()) asBrowser = firstLinesOfPaste(asBrowser);
                    var without = filterPaste(asBrowser);
                    // The paste plugin parses the paste after this listener (carryNames).
                    e.content = forPasteDocument(forPreElement(carryNames(without.content !== null ? without.content : asBrowser, null, true, !!preOfSelection(), sidesOfCaret())));
                    // A second insert moves the content under the place of the first paste.
                    if (asking) { e.preventDefault(); return; }
                    // No question about a paste that an earlier listener cancelled, such as the
                    // paste_preprocess filter of a page. The editor inserts nothing of it.
                    if (e.isDefaultPrevented()) return;
                    if (without.items.length === 0) { beforePasteParse(); return; }
                    // For a role with no keep button, no question when the filter changes nothing
                    // that the editor inserts: the editor then removes each item itself. The
                    // editor of a trusted role keeps the items. A paste into a pre element goes
                    // in as lines, with or without the filter (forPreElement). So the test
                    // reads the lines of the paste as it came.
                    // - The filter also removes some white space beside a script element. White space is no
                    //   item, so the test ignores it.
                    // - Without its items, a paste at the end of a line can hold nothing but white space, which
                    //   goes there. The dialog box then opens, because its default choice keeps a selected text.
                    var sameWithoutItems = function () {
                        var given = forPreElement(asBrowser), read = function (markup, plain) { return asTheEditorReads(unmarkGroups(markup), plain); };
                        var left = read(without.content).replace(whiteSpaceGroup, '');
                        if (left === '') return read(preOfSelection() ? given : asBrowser, true) === read(without.content, true);
                        return read(given).replace(whiteSpaceGroup, '') === left;
                    };
                    if (!trusted && sameWithoutItems()) return;
                    e.preventDefault();
                    ask(without.items, without.content, pasteAsGiven, e.internal);
                });
            });

            editor.addMenuItem('append_line', {
                text: 'New line at the end',
                context: 'insert',
                onclick: function () { editor.dom.add(editor.getBody(), 'p', {}, '-New line-');  }
            });
            editor.addMenuItem('add_line', {
                text: 'New line',
                context: 'insert',
                onclick: function () { editor.insertContent('<p>-New line-</p>');  }
            });

            // eval all extra setups
            for(var ff in tinymce_global_settings["setups"]) tinymce_global_settings["setups"][ff](editor);

            editor.on('postRender', function(e) {
                editor.settings.onPostRender(editor);
                // eval all extra setups
                for(var ff in tinymce_global_settings["post_render"]) tinymce_global_settings["post_render"][ff](editor);
            });

            editor.on('init', function(e) {
                for(var ff in tinymce_global_settings["init"]) tinymce_global_settings["init"][ff](editor);

                // Content guard for the cold-boot / background-tab init race: when the edit form is
                // opened in a background tab on a cold server, the browser throttles the tab and
                // TinyMCE can initialize empty even though the server rendered the post content into
                // the textarea -- the field's live value is blanked before TinyMCE reads it. The
                // DOM still holds the server value in `defaultValue`, so restore it when the editor
                // came up empty but the server value did not. Skip Translatable clones and encoded
                // multi-language values (leading `<!--:`), whose per-locale decoding Translatable owns.
                var ta = document.getElementById(editor.id);
                if (ta && !ta.classList.contains('translate-item') &&
                    (editor.getContent() || '').length === 0 &&
                    (ta.defaultValue || '').length > 0 &&
                    ta.defaultValue.indexOf('<!--:') !== 0) {
                    editor.setContent(ta.defaultValue);
                    editor.save();
                }
            });
        },
        onPostRender: function(editor){}
    };
    for(var ff in tinymce_global_settings["settings"]) tinymce_global_settings["settings"][ff](settings, def);
    return $.extend({}, def, settings);
}