#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

use Test::More;

use AccessSystem::HTMLToText qw/html_to_text/;

binmode(Test::More->builder->$_, ':encoding(UTF-8)') for qw/output failure_output/;

my @tests = (
    [ 'Paragraphs and headings are separated by blank lines',
      '<h3>Dear Bob,</h3><p>One</p>   <p>Two</p>',
      "Dear Bob,\n\nOne\n\nTwo\n" ],
    [ 'Line breaks and spaces in the source are just spaces',
      "<p>\n  One\n  two,   three\n</p>",
      "One two, three\n" ],
    [ 'br is a new line, including any trailing one',
      "<p>Bank: Barclays<br/>\nAccount: 1<br>\nRef: SM0001<br/></p><p>Bye</p>",
      "Bank: Barclays\nAccount: 1\nRef: SM0001\n\nBye\n" ],
    [ 'blockquote is a block',
      '<p>Pay:</p><blockquote> To: Us<br/> Ref: 1 </blockquote><p>Bye</p>',
      "Pay:\n\nTo: Us\nRef: 1\n\nBye\n" ],
    [ 'List items are indented lines',
      "<p>Pay:</p>\n<ul>\n <li>To: Us</li>\n <li> Ref: 1</li>\n</ul>\n<p>Bye</p>",
      "Pay:\n\n To: Us\n Ref: 1\n\nBye\n" ],
    [ 'A list (incorrectly) inside a paragraph',
      "<p>Pay:\n<ul>\n <li>To: Us</li>\n</ul>\n</p>\n<p>Bye</p>",
      "Pay:\n\n To: Us\n\nBye\n" ],
    [ 'Inline formatting is removed',
      '<p>Use a <strong>Standing <em>Order</em></strong>.</p>',
      "Use a Standing Order.\n" ],
    [ 'Link in a sentence',
      "<p>Read the <a href='https://example.com/a?b=1&amp;c=2'>guide</a>.</p>",
      "Read the guide (https://example.com/a?b=1&c=2).\n" ],
    [ 'Link on its own',
      '<p> <a href="https://example.com/">The guide</a> </p>',
      "The guide: https://example.com/\n" ],
    [ 'Link showing its own url',
      '<p>See <a href="https://example.com/">https://example.com/</a></p>',
      "See https://example.com/\n" ],
    [ 'Email link',
      '<p>Email <a href="mailto:info@example.com">info@example.com</a> or <a href="mailto:bob@example.com">Bob</a></p>',
      "Email info\@example.com or Bob (bob\@example.com)\n" ],
    [ 'Link without a destination',
      '<p>An <a name="x">anchor</a> here</p>',
      "An anchor here\n" ],
    [ 'Button between paragraphs',
      '<div><p>Please</p><a href="https://example.com/" class="big button">Confirm</a><p>Bye</p></div>',
      "Please\n\nConfirm: https://example.com/\n\nBye\n" ],
    [ 'Buttons in a list',
      '<ul><li><a href="https://a/" class="button">Confirm A</a></li><li><a href="https://b/" class="button">Confirm B</a></li></ul>',
      " Confirm A: https://a/\n Confirm B: https://b/\n" ],
    [ 'Entities and unescaped characters',
      "<p>&pound;5 &amp; up, box & contents,&nbsp;Settings -> Key, \x{142}\xd6</p>",
      "£5 & up, box & contents, Settings -> Key, łÖ\n" ],
    [ 'Head, comments and images are left out',
      '<html><head><title>T</title><style>p { color: red }</style></head><body><!-- C --><img src="x" alt="Logo"><p>Hi</p></body></html>',
      "Hi\n" ],
    [ 'Only the content, if marked',
      '<body><p>Header</p><div class="content"><p>Hi</p></div><p>Footer</p></body>',
      "Hi\n" ],
    [ 'Nothing', '', "\n" ],
);

is(html_to_text($_->[1]), $_->[2], $_->[0]) for @tests;

done_testing;
