package AccessSystem::TestEnv;

use strict;
use warnings;

use File::Basename qw(dirname);
use File::Spec;
use File::Temp qw(tempdir);

=head1 NAME

AccessSystem::TestEnv - Isolated environment for AccessSystem tests

=head1 SYNOPSIS

    use lib 't/lib';
    use AccessSystem::TestEnv;    # before Catalyst::Test
    use AccessSystem::Fixtures;

    my $schema = AccessSystem::TestEnv::fresh_schema();
    AccessSystem::Fixtures::create_tiers($schema);

    # only for tests that make requests, uses the same database as $schema:
    use Catalyst::Test 'AccessSystem::API';

=head1 DESCRIPTION

Loading this module points the application at a temporary directory
containing its own config and SQLite database, removed when the test
exits. Tests therefore need no local configuration, never touch the
developer's own database, and can run in parallel. Emails are captured
in memory instead of being sent.

=cut

my $dir  = tempdir('accesssystem-test-XXXXXX', TMPDIR => 1, CLEANUP => 1);
my $dsn  = "dbi:SQLite:$dir/test.db";
my $conf = "$dir/accesssystem_api.conf";

open my $fh, '>', $conf or die "Can't write $conf: $!";
print $fh <<"CONF";
<Model::AccessDB>
  <connect_info>
    dsn $dsn
  </connect_info>
</Model::AccessDB>
<Plugin::Session>
  storage $dir/session
</Plugin::Session>
<HTML::FormHandlerX::Field::noCAPTCHA>
  site_key dummy
  secret_key dummy
</HTML::FormHandlerX::Field::noCAPTCHA>
<OneAll>
  subdomain dummy
  domain dummy.invalid
  public_key dummy
  private_key dummy
</OneAll>
<authen_cookie>
  name access_system_test
  mac_secret test-only
</authen_cookie>
base_url http://localhost/
CONF
close $fh or die "Can't write $conf: $!";

# t/lib/AccessSystem/TestEnv.pm -> repository root, for templates
$ENV{CATALYST_HOME} = File::Spec->rel2abs(
    File::Spec->catdir(dirname(__FILE__), (File::Spec->updir) x 3));
$ENV{ACCESSSYSTEM_API_CONFIG} = $conf;
delete $ENV{ACCESSSYSTEM_API_CONFIG_LOCAL_SUFFIX};
# Email::Sender::Simple prefers this over any transport passed to it
$ENV{EMAIL_SENDER_TRANSPORT} = 'Test';

=head2 fresh_schema()

Returns an L<AccessSystem::Schema> connected to a newly created, empty
database. Any previous database in this test is discarded.

=cut

my $schema;

sub fresh_schema {
    require AccessSystem::Schema;

    $schema->storage->disconnect if $schema;
    unlink "$dir/test.db";
    $schema = AccessSystem::Schema->connect($dsn);
    $schema->deploy();

    return $schema;
}

1;
