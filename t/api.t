#!/usr/bin/env perl
use strict;
use warnings;

use Test::More;
use DateTime;
use JSON::MaybeXS;

use lib 't/lib';
use AccessSystem::TestEnv;
use AccessSystem::Fixtures;

use Catalyst::Test 'AccessSystem::API';

my $schema = AccessSystem::TestEnv::fresh_schema();
AccessSystem::Fixtures::create_tiers($schema);

# The app must be using the temporary database, not a developer's own
is(AccessSystem::API->model('AccessDB')->schema->storage->connect_info->[0]{dsn},
   $schema->storage->connect_info->[0], 'App uses the test database');

action_ok('/login');

# /verify, as called by the door controller
my $door = $schema->the_door;
my $member = AccessSystem::Fixtures::create_person($schema, name => 'Door Tester');
$member->create_related('tokens', { id => '12345678', type => 'test token' });
$member->create_related('allowed', { tool => $door, is_admin => 0 });
$member->allowed->first->update({ pending_acceptance => 'false' });

sub verify {
    my ($token) = @_;
    # Each scan is logged, and only one per tool per second can be (primary key)
    $schema->resultset('UsageLog')->delete;
    my $res = request("/verify?token=$token&thing=" . $door->id);
    ok($res->is_success, "verify $token responds");
    return decode_json($res->content);
}

my $unknown = verify('87654321');
is($unknown->{access}, 0, 'Unknown token is refused');
like($unknown->{error}, qr/not recognised/, '.. with a reason');

my $unpaid = verify('12345678');
is($unpaid->{access}, 0, 'Unpaid member is refused');
like($unpaid->{error}, qr/expired/, '.. with a reason');

$member->create_related('payments', {
    paid_on_date    => DateTime->now->subtract(days => 1),
    expires_on_date => DateTime->now->add(months => 1),
    amount_p        => $member->dues,
});
my $paid = verify('12345678');
is($paid->{access}, 1, 'Paid up member is let in');
is($paid->{person}{name}, 'Door Tester', '.. and identified');

done_testing;
