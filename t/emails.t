#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

use Test::More;
use Email::MIME;
use File::Basename qw/basename/;

use lib 't/lib';
use AccessSystem::TestEnv;
use AccessSystem::Fixtures;
use AccessSystem::Emailer;

=head1 DESCRIPTION

Creates every type of email in root/src/emails, and checks the html and
plain text versions of it.

=cut

my $schema = AccessSystem::TestEnv::fresh_schema();
AccessSystem::Fixtures::create_tiers($schema);

my $emailer = AccessSystem::Emailer->new(config => { emails => { cc => 'cc@example.com' } });
my $link = 'http://localhost/confirm?token=ABC-123';

# type, variables, text that must be in the plain text version
my @emails = (
    [ 'app_login_email', { success => 1, login_token => 'TOKEN1', link => $link },
      'continue: TOKEN1', 'Swindon Makerspace' ],
    [ 'app_login_email', { success => 0, login_token => '', link => $link },
      "please visit $link", 'Swindon Makerspace' ],
    [ 'box_reminder_email', { now_plus_one_month => 'Fri, 1 January 2027', dues_nice => '25.00' },
      'after Fri, 1 January 2027,', "\nMonthly fee: £25.00/month\nTo: Swindon Makerspace CIC\n", 'https://forms.gle/' ],
    [ 'confirm_telegram', { telegram_user => 'bob_tg', link => $link },
      'ID of bob_tg to', "\nConfirm: $link\n" ],
    [ 'donation_access_denied', {}, '/month' ],
    [ 'first_payment', {},
      'email us at info@swindon-makerspace.org or', 'here (https://www.parkinggenie.co.uk/22959).' ],
    [ 'inducted_on', { tool_name => 'Laser', link => $link, lone_working_allowed => 1 },
      'inducted on the Laser.', "\nConfirm: $link\n" ],
    # specific tools use inducted_on, unless they have their own template
    [ 'inducted_on|laser', { tool_name => 'Laser', link => $link, lone_working_allowed => 0 },
      'inducted on the Laser.', 'lone worker policy (https://docs.google.com/', "\nConfirm: $link\n" ],
    [ 'inducted_on|health_and_safety_policy', { tool_name => 'Health and Safety Policy', link => $link, lone_working_allowed => 1 },
      'our health and safety policy (https://docs.google.com/', "\nConfirm: $link\n" ],
    [ 'inducted_on_all',
      { h_and_s => 1, links => [ { tool => 'Laser', link => "$link-1", lone_worker_allowed => 0 },
                                 { tool => 'Saw', link => "$link-2", lone_worker_allowed => 1 } ] },
      "\n Confirm Laser (No lone working): $link-1\n Confirm Saw: $link-2\n",
      "\nReview Health and Safety Policy: https://docs.google.com/", "\nLone Working Tools\n\nTools that" ],
    [ 'membership_fees_change', { last_pay => undef },
      "\n Monthly fee: £25.00/month\n To: Swindon Makerspace CIC\n" ],
    [ 'move_to_donation_tier', { current_balance => 2000, min_dues => 2500 },
      'Difference to pay: -5.00', "\n Monthly fee: £25.00/month\n" ],
    [ 'rejoin_payment', {},
      'membership guide (https://docs.google.com/', 'Telegram group (https://t.me/' ],
    [ 'reminder_email', { paid_date => 'Mon, 1 June 2026', expires_date => 'Wed, 1 July 2026' },
      'on Mon, 1 June 2026, and', 'since Wed, 1 July 2026.', 'https://forms.gle/' ],
    [ 'send_membership_email', { dues_nice => '25.00', access => '24x7' },
      'your 24x7 access', "\nMonthly fee: £25.00/month\nTo: Swindon Makerspace CIC\n", "\nBank Ref: SM" ],
);

my %tested;
foreach my $test (@emails) {
    my ($type, $vars, @expected) = @$test;
    # Names from SQLite are utf-8 bytes
    my $name = 'Zoë & Test';
    utf8::encode(my $name_bytes = $name);
    my $person = AccessSystem::Fixtures::create_person($schema, name => $name_bytes);

    (my $template = $type) =~ s/\W/_/g;
    $template =~ s/^inducted_on_laser$/inducted_on/;
    $tested{$template} = 1;

    subtest $type => sub {
        # member.oldtier doesn't exist, so this has never been sent
        local $TODO = 'needs the price of the old tier' if $type eq 'donation_access_denied';

        my $comm = $person->create_communication('Test subject', $type, $vars);
        ok($comm, 'created') or return;
        $comm->discard_changes;

        # As received
        my $email = Email::MIME->new($emailer->generate_email($comm)->as_string);
        my ($text_part, $html_part, @others) = $email->parts;
        is(scalar @others, 0, 'two versions');
        like($text_part->content_type, qr{^text/plain}, 'plain text is first');
        like($html_part->content_type, qr{^text/html}, 'html is second');

        my $html = $html_part->body_str;
        like($html, qr/<html/, 'html has the layout');
        like($html, qr/Dear \Q$name\E,|Hello, \Q$name\E,/, 'html has the name');

        (my $text = $text_part->body_str) =~ s/\r\n/\n/g;
        like($text, qr/\A(?:Dear|Hello,) \Q$name\E,\n\n/, 'text starts with the name');
        like($text, qr/\n\nRegards,\n(?:\n)?Swindon Makerspace\n\z|\n\nSwindon Makerspace\n\z/, 'text ends without a footer');
        unlike($text, qr/<\/?\w+[^>]*>|&\w+;|\[%|%\]|\\n/, 'no html or template code in text');
        like($text, qr/\Q$_\E/, "text has '" . ($_ =~ s/\s+/ /gr) . "'") for @expected;
    };
}

my @templates = map { basename($_, '.html') } glob("$ENV{CATALYST_HOME}/root/src/emails/*.html");
is_deeply([ sort keys %tested ], [ sort @templates ], 'All templates are tested');

foreach my $template (@templates) {
    open my $fh, '<:raw', "$ENV{CATALYST_HOME}/root/src/emails/$template.html" or die $!;
    my $content = do { local $/; <$fh> };
    unlike($content, qr/[^\x00-\x7F]/, "$template.html is ASCII, uses entities");
}

{
    my $person = AccessSystem::Fixtures::create_person($schema);
    my $error = '';
    local *STDERR;
    open STDERR, '>', \$error or die $!;
    is($person->create_communication('Test subject', 'no_such_email'), undef, 'Unknown type is not created');
    like($error, qr/no_such_email\.html/, '.. and the missing template is reported');
}

done_testing;
