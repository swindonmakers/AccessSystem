#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib 't/lib';
use AccessSystem::TestEnv;
use AccessSystem::Fixtures;

# Deploy schema and create fixtures
my $schema = AccessSystem::TestEnv::fresh_schema();
AccessSystem::Fixtures::create_tiers($schema);

use Catalyst::Test 'AccessSystem::API';

# Test that the app loads and responds to requests
ok( request('/login')->is_success, 'Request to /login should succeed' );
ok( request('/register')->is_success, 'Request to /register should succeed' );

done_testing();
