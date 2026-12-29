package AccessSystem::HTMLToText;

use strict;
use warnings;

use Exporter 'import';
use HTML::TreeBuilder;

our @EXPORT_OK = qw/html_to_text/;

=head1 NAME

AccessSystem::HTMLToText - Create the plain text version of an HTML email

=head1 SYNOPSIS

    use AccessSystem::HTMLToText qw/html_to_text/;

    my $text = html_to_text($html);

=head1 DESCRIPTION

=head2 html_to_text

Takes a string of HTML, returns it as plain text. Both are character
strings, not encoded bytes.

If there is an element with the class C<content> (see
F<root/src/emails/layout.html.tt>) only that is converted, which leaves
out the header and footer. Otherwise the whole body is.

=over

=item Paragraphs, headings, blockquotes, and other blocks

Separated by a blank line.

=item br

A new line. New lines in the HTML itself are just spaces, as in a browser.

=item li

A line each, indented by a space.

=item Links within a sentence

C<text (url)>

=item Links on their own, or with the class C<button>

C<text: url>, buttons are also separated by blank lines.

=item Email (mailto) links, links whose text is the url

Just the address.

=item Everything else, eg: strong

Just the text. Images are left out.

=back

=cut

my %is_block = map { $_ => 1 } qw/
    address blockquote body center div h1 h2 h3 h4 h5 h6 ol p pre table td th tr ul
/;
my %is_ignored = map { $_ => 1 } qw/head script style title/;

# Placeholder for indentation, as other spaces at the start of a line are removed
my $INDENT = "\x01";

sub html_to_text {
    my ($html) = @_;

    my $tree = HTML::TreeBuilder->new;
    $tree->parse_content($html);
    my $content = $tree->look_down(class => qr/(?:^|\s)content(?:\s|$)/)
        || $tree->find('body');
    my $text = _convert($content);
    $tree->delete;

    $text =~ s/ +/ /g;
    $text =~ s/ ?\n ?/\n/g;
    $text =~ s/$INDENT ?/ /g;
    $text =~ s/\n{3,}/\n\n/g;
    $text =~ s/^\n+//;
    $text =~ s/\s+$//;

    return "$text\n";
}

sub _convert {
    my ($node) = @_;

    if (!ref $node) {
        $node =~ s/[\s\xA0$INDENT]+/ /g;
        return $node;
    }

    my $tag = $node->tag;
    return '' if $is_ignored{$tag};
    return "\n" if $tag eq 'br';

    my $text = join('', map { _convert($_) } $node->content_list);
    return _convert_link($node, $text) if $tag eq 'a';
    return "\n$INDENT$text" if $tag eq 'li';
    return "\n\n$text\n\n" if $is_block{$tag};
    return $text;
}

sub _convert_link {
    my ($link, $text) = @_;

    my $url = $link->attr('href');
    return $text if !$url;

    $text =~ s/^\s+|\s+$//g;
    $url =~ s/^mailto://i;
    return $url if $text eq '' || $text eq $url;

    my $alone = !grep { ref $_ ? $_ != $link : /[^\s\xA0]/ } $link->parent->content_list;
    return "$text: $url" if $alone;
    return "\n\n$text: $url\n\n" if ($link->attr('class') || '') =~ /(?:^|\s)button(?:\s|$)/;
    return "$text ($url)";
}

1;
