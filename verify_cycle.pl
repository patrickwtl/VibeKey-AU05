#!/usr/bin/perl
use strict;
use warnings;
use utf8;
use open qw(:std :encoding(UTF-8));
use FindBin qw($Bin);
use Time::HiRes qw(sleep);
use Encode qw(encode_utf8);

sub read_command {
    my @args = map { encode_utf8($_) } @_;
    open my $fh, "-|", @args or die "无法执行验证命令。\n";
    local $/;
    my $output = <$fh> // "";
    close $fh or die "验证命令失败。\n";
    return $output;
}

# Run with exactly one watcher already active. This script only reads the default input.
sub input_kind {
    my $v = read_command("$Bin/.build/InputDevice", "status");
    chomp $v;
    return $v;
}
die "请先确认开机且输入为 AU05。\n" unless input_kind() eq "au05";
for my $i (0,1) {
    my $msg = $i ? "已确认自动切回内置麦克风。现在打开话筒，等连接稳定后点「已开机」，保持开机。"
                 : "请只关闭话筒，等连接断开后点「已关机」。请保持关机，等下一步提示再开机。";
    my $answer = $i ? "已开机" : "已关机";
    my $step = $i+1;
    my $reply = read_command('/usr/bin/osascript',
        '-e', qq{set r to display dialog "$msg" buttons {"停止","$answer"} default button "$answer" with title "Vibe Key · 自动验证 $step / 2" giving up after 180},
        '-e', 'if gave up of r then return "timeout"', '-e', 'return button returned of r');
    die "验证已停止。\n" unless $reply =~ /^\Q$answer\E\s*$/;
    my $expected = $i ? 'au05' : 'builtin';
    for (1..6) {
        last if input_kind() eq $expected;
        sleep 0.65;
    }
    die "第 $step 步默认输入不符。\n" unless input_kind() eq $expected;
    print "第 $step 步系统读回 $expected\n";
}
