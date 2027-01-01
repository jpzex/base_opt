#!/system/bin/sh
# base_opt.sh
# Version 1.4
# 2027-01-01 @ 00:00 (UTC) - Happy New Year!
# ID: w9a1s
# Do not steal
# Written by @jpzex (XDA & Telegram)
# with help of @InoCity, @GMnevs (Telegram)
# and AI tools like ChatGPT, Gemini and Fable
# (proper vibe coding is so real, guys)
# Use at your own risk! 

# Are you root?
[ "$(id -u)" -ne 0 ] && {
    echo "Run script as root." >&2
    exit 1
}

##### USER SET VARIABLES #####

# Dump mode (0 or 1): save a log file showing everything the script is meant to change. Check at the end of the script for more info.

dump=0

# Dry run mode (0 or 1): if dump=1, it will take note of everything that would change but won't apply anything.

dryrun=0

# Debug run (0 or 1): print on screen the duration of each script step. Even though it is completely independent from dryrun or dump, they make the script run slower so the timing will be delayed a few ms.

debug=0

##### DO NOT EDIT BELOW THIS LINE #####

#set -xv # debug

scriptname=base_opt

# Generic optimizations.
# May not affect battery usage, just remove bottlenecks.

debug_run(){

TIME M1
TIME M2
TIME M4
TIME M5
TIME M8

}

main_opt(){

M1
M2
M4
M5
M8

}

#===================================================#

# Module 1: Reduce mountpoint overhead

M1(){
    local mnt_dev mnt_path mnt_fs opts rest
    local seen_devs=" " flags opt opt_applied df_line
    local has_fstrim=0 esc_mp

    command -v fstrim >/dev/null 2>&1 && has_fstrim=1
    [ -r /proc/mounts ] || return 0

    while read -r mnt_dev mnt_path mnt_fs opts rest; do
        case "$mnt_fs" in
            ext4|f2fs) ;;
            *) continue ;;
        esac

        case ",$opts," in
            *,ro,*) continue ;;
        esac

        [ -z "$mnt_path" ] && mnt_path="/"
        case "$mnt_path" in
            /) ;;
            */) mnt_path="${mnt_path%/}" ;;
        esac

        case "$mnt_path" in
			/apex/*|/storage/emulated*|/mnt/runtime*|/mnt/user*|/data_mirror*|/sbin/.magisk*|*/mirror/*) continue ;;
		esac

        case "$seen_devs" in
            *" $mnt_dev "*) continue ;;
        esac
        seen_devs="$seen_devs$mnt_dev "

        _compat_mntpt "$mnt_path" || continue

        case "$mnt_fs" in
            ext4) flags="commit=10" ;;
            f2fs) flags="flush_merge" ;;
            *) continue ;;
        esac

        esc_mp="$mnt_path"
        case "$esc_mp" in
            *"'"*)
                esc_mp="$(printf '%s' "$esc_mp" | sed "s/'/'\\\\''/g")"
                ;;
        esac

        for opt in $flags; do
            opt_applied=0
            case ",$opts," in
                *,"$opt",*) opt_applied=1 ;;
            esac
            [ "$opt_applied" -eq 1 ] && continue

            wrcmd "mount -o remount,$opt '$esc_mp'" \
                  "awk -v m='$esc_mp' '\$2 == m {print; exit}' /proc/mounts"
        done

        if [ "$has_fstrim" -eq 1 ]; then
            if [ "${dump:-0}" -eq 1 ] || [ "${dryrun:-0}" -eq 1 ]; then
                df_line="$(df -P -h "$mnt_path" 2>/dev/null | awk 'END {print}')"
                [ -z "$df_line" ] && df_line="$(df -h "$mnt_path" 2>/dev/null | awk 'END {print}')"
            fi

            if [ "${dryrun:-0}" -eq 0 ]; then
                [ "${dump:-0}" -eq 1 ] && printf 'WRCMD - A: %s\nWRCMD - B: fstrim -v %s (sync)\n\n' "$df_line" "$mnt_path" >> "$dpath"
                fstrim -v "$mnt_path" >/dev/null 2>&1 || {
                    [ "${dump:-0}" -eq 1 ] && printf 'WRCMD - ERROR executing: fstrim -v %s\n\n' "$mnt_path" >> "$dpath"
                }
            else
                if [ "${dump:-0}" -eq 1 ]; then
                    printf 'WRCMD - A: %s\nWRCMD - B: fstrim -v %s (dryrun)\n\n' "$df_line" "$mnt_path" >> "$dpath"
                else
                    printf 'WRCMD - A: %s\nWRCMD - B: fstrim -v %s\n' "$df_line" "$mnt_path"
                fi
            fi
        fi
    done < /proc/mounts
}

#===================================================#

# Module 2: Sysctl Tweaks (better network stability, decrease processing overhead and efficient memory usage)

M2(){
local sysctl_list='

# fs
fs.aio-max-nr = 262144
fs.pipe-max-size = 262144
fs.suid_dumpable = 0

# kernel
kernel.audit_enable = 0
kernel.bpf_stats_enabled = 0
kernel.core_pattern = /dev/null
kernel.ftrace_dump_on_oops = 0
kernel.ftrace_enabled = 0
kernel.nohz_balance_kick = 1
kernel.perf_cpu_time_max_percent = 1
kernel.perf_event_max_sample_rate = 10
kernel.perf_event_max_stack = 0
kernel.perf_event_paranoid = 3
kernel.print-fatal-signals = 0
kernel.printk = 1 4 1 7
kernel.printk_delay = 0
kernel.printk_devkmsg = off
kernel.printk_ratelimit = 10
kernel.printk_ratelimit_burst = 2
kernel.sched_nr_migrate = 16
kernel.sched_prefer_spread = 0
kernel.sched_schedstats = 0
kernel.sched_sync_hint_enable = 1
kernel.sched_tick_max_deferment = 2000000
kernel.sched_tunable_scaling = 0
kernel.sched_util_clamp_max = 1024
kernel.sched_util_clamp_min = 0
kernel.tracepoint_printk = 0
kernel.warn_limit = 0

# net core + unix
net.core.busy_poll = 0
net.core.busy_read = 0
net.core.dev_weight = 64
net.core.high_order_alloc_disable = 0
net.core.netdev_budget = 512
net.core.netdev_budget_usecs = 5000
net.core.netdev_max_backlog = 256
net.core.somaxconn = 512
net.unix.max_dgram_qlen = 512

# net ipv4
net.ipv4.ip_no_pmtu_disc = 0
net.ipv4.ipfrag_max_dist = 128
net.ipv4.min_pmtu = 1280
net.ipv4.tcp_abort_on_overflow = 0
net.ipv4.tcp_autocorking = 0
net.ipv4.tcp_dsack = 1
net.ipv4.tcp_early_retrans = 2
net.ipv4.tcp_ecn = 2
net.ipv4.tcp_fack = 1
net.ipv4.tcp_fastopen = 1
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_frto = 1
net.ipv4.tcp_keepalive_intvl = 10
net.ipv4.tcp_keepalive_probes = 3
net.ipv4.tcp_keepalive_time = 240
net.ipv4.tcp_low_latency = 0
net.ipv4.tcp_moderate_rcvbuf = 1
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_no_metrics_save = 1
net.ipv4.tcp_orphan_retries = 2
net.ipv4.tcp_reordering = 5
net.ipv4.tcp_retries1 = 3
net.ipv4.tcp_retries2 = 10
net.ipv4.tcp_rfc1337 = 0
net.ipv4.tcp_sack = 1
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_syn_retries = 4
net.ipv4.tcp_synack_retries = 3
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_window_scaling = 1

# net netfilter
net.netfilter.nf_conntrack_acct = 0
net.netfilter.nf_conntrack_helper = 0
net.netfilter.nf_conntrack_log_invalid = 0
net.netfilter.nf_conntrack_tcp_timeout_established = 600

# VM
vm.block_dump = 0
vm.compact_unevictable_allowed = 0
vm.laptop_mode = 0
vm.oom_kill_allocating_task = 0
vm.oom_dump_tasks = 0
vm.panic_on_oom = 0
vm.stat_interval = 3
vm.want_old_faultaround_pte = 1
'

apply_sysctl() {
    local key val line k_path k_rem k_seg cr
    cr="$(printf '\r')"

    while IFS= read -r line; do
        line="${line%"$cr"}"

        case "$line" in
            ""|\#*) continue ;;
        esac

        key="${line%%=*}"
        val="${line#*=}"

        key="${key#"${key%%[! 	]*}"}"
        key="${key%"${key##*[! 	]}"}"
        val="${val#"${val%%[! 	]*}"}"
        val="${val%"${val##*[! 	]}"}"

        k_path="/proc/sys"
        k_rem="$key"
        while [ -n "$k_rem" ]; do
            case "$k_rem" in
                *.*)
                    k_seg="${k_rem%%.*}"
                    k_rem="${k_rem#*.}"
                    ;;
                *)
                    k_seg="$k_rem"
                    k_rem=""
                    ;;
            esac
            k_path="$k_path/$k_seg"
        done

        [ -e "$k_path" ] || continue
        wrc "$k_path" "$val"
    done <<EOF
$1
EOF
}

apply_sysctl "$sysctl_list"

}

#===================================================#

# Module 4: Improve transfer bandwidth and latency

M4(){

local x bname skip rem add_rnd=0 kver="" kmaj=0 kmin=0

if [ -r /proc/sys/kernel/osrelease ]; then
    read -r kver < /proc/sys/kernel/osrelease 2>/dev/null
    kmaj="${kver%%.*}"
    kmin="${kver#*.}"
    kmin="${kmin%%.*}"
    kmin="${kmin%%-*}"
    case "$kmaj" in ''|*[!0-9]*) kmaj=0 ;; esac
    case "$kmin" in ''|*[!0-9]*) kmin=0 ;; esac
    if [ "$kmaj" -gt 0 ]; then
        if [ "$kmaj" -lt 4 ] || { [ "$kmaj" -eq 4 ] && [ "$kmin" -lt 8 ]; }; then
            add_rnd=1
        fi
    fi
fi

check_mmc_removable(){
    local blk="$1"
    local rem_path="/sys/block/$blk/removable"
    local mnt_dev mnt_path mnt_rest
    local vol_mm part dev_mm found=0

    rem=1

    if [ -r "$rem_path" ]; then
        read -r rem < "$rem_path" 2>/dev/null
        case "$rem" in
            0|1) ;;
            *) rem=1 ;;
        esac
    fi

    if [ "$rem" = "0" ] && [ -r /proc/mounts ]; then
        while read -r mnt_dev mnt_path mnt_rest; do
            case "$mnt_path" in
                /mnt/media_rw/sdcard1|/storage/sdcard1|/mnt/media_rw/extSdCard|/mnt/media_rw/[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]-[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) ;;
                *) continue ;;
            esac

            case "$mnt_dev" in
                "/dev/block/$blk"|"/dev/block/${blk}p"[0-9]*)
                    found=1
                    break
                ;;
                /dev/block/vold/public:*|/dev/block/vold/[0-9]*:[0-9]*)
                    vol_mm="${mnt_dev##*/}"
                    vol_mm="${vol_mm#public:}"
                    case "$vol_mm" in
                        *,*) vol_mm="${vol_mm%%,*}:${vol_mm#*,}" ;;
                    esac
                    for part in "/sys/block/$blk" "/sys/block/$blk/${blk}p"[0-9]*; do
                        [ -r "$part/dev" ] || continue
                        read -r dev_mm < "$part/dev" 2>/dev/null
                        if [ "$dev_mm" = "$vol_mm" ]; then
                            found=1
                            break
                        fi
                    done
                    [ "$found" -eq 1 ] && break
                ;;
            esac
        done < /proc/mounts

        [ "$found" -eq 1 ] && rem=1
    fi
}

iotweak(){
    local q="$1/queue"
    local hw sc w_sched t_wait
    local max_sec="$2" nr_req="$3" ra_kb="$4" nomerge="$5" rq_aff="$6"

    set_iosched() {
        case "$sc" in
            *"[$1]"*) ;;
            *) wrc "$q/scheduler" "$1" ;;
        esac
        w_sched="$q/iosched"
        t_wait=0
        while [ ! -d "$w_sched" ] && [ "$t_wait" -lt 10 ]; do
            _compat_sleep 0.01
            t_wait=$((t_wait + 1))
        done
    }

    if [ "$skip" -eq 1 ]; then
        if [ -r "$q/scheduler" ]; then
            read -r sc < "$q/scheduler" 2>/dev/null
            case "$sc" in
                *\[none\]*) ;;
                *) wrc "$q/scheduler" "none" ;;
            esac
        fi
    elif [ -r "$q/scheduler" ]; then
        read -r sc < "$q/scheduler" 2>/dev/null
        case "$sc" in
            *mq-deadline*)
                set_iosched "mq-deadline"
                wrc "$w_sched/fifo_batch" "16"
                wrc "$w_sched/front_merges" "1"
                wrc "$w_sched/read_expire" "100"
                wrc "$w_sched/write_expire" "2000"
                wrc "$w_sched/writes_starved" "6"
            ;;
            *bfq*)
                set_iosched "bfq"
                wrc "$w_sched/back_seek_max" "0"
                wrc "$w_sched/low_latency" "1"
                wrc "$w_sched/slice_idle" "0"
                wrc "$w_sched/quantum" "16"
                wrc "$w_sched/strict_guarantees" "0"
            ;;
            *cfq*)
                set_iosched "cfq"
                wrc "$w_sched/slice_idle" "0"
                wrc "$w_sched/back_seek_max" "1048576"
                wrc "$w_sched/back_seek_penalty" "1"
                wrc "$w_sched/fifo_expire_async" "500"
                wrc "$w_sched/fifo_expire_sync" "125"
                wrc "$w_sched/low_latency" "1"
                wrc "$w_sched/target_latency" "150"
                wrc "$w_sched/group_idle" "0"
                wrc "$w_sched/slice_async" "200"
                wrc "$w_sched/slice_async_rq" "2"
                wrc "$w_sched/slice_sync" "100"
                wrc "$w_sched/quantum" "8"
            ;;
            *deadline*)
                set_iosched "deadline"
                wrc "$w_sched/fifo_batch" "16"
                wrc "$w_sched/front_merges" "1"
                wrc "$w_sched/read_expire" "200"
                wrc "$w_sched/write_expire" "3000"
                wrc "$w_sched/writes_starved" "6"
            ;;
        esac
    fi

    if [ -r "$q/max_hw_sectors_kb" ]; then
        read -r hw < "$q/max_hw_sectors_kb" 2>/dev/null
        case "$hw" in
            ''|*[!0-9]*) hw="" ;;
        esac
        if [ -n "$hw" ] && [ "$max_sec" -le "$hw" ]; then
            wrc "$q/max_sectors_kb" "$max_sec"
        fi
    fi

    wrc "$q/nr_requests" "$nr_req"
    wrc "$q/read_ahead_kb" "$ra_kb"
    wrc "$q/nomerges" "$nomerge"
    wrc "$q/rq_affinity" "$rq_aff"
    wrc "$q/iostats" "0"
    if [ "$skip" -eq 0 ]; then
        wrc "$q/add_random" "$add_rnd"
    else
        wrc "$q/add_random" "0"
    fi
    wrc "$q/rotational" "0"
}

for x in /sys/block/mmcblk* /sys/block/sd* /sys/block/dm* /sys/block/loop* /sys/block/zram*; do
    [ -d "$x/queue" ] || continue
    bname="${x##*/}"

    case "$bname" in
        *rpmb|*boot[0-9]*) continue ;;
    esac

    case "$bname" in
        mmcblk*)
            skip=0
            check_mmc_removable "$bname"
            if [ "$rem" = "0" ]; then
                iotweak "$x" 512 128 256 0 1
            else
                iotweak "$x" 128 32 128 0 1
            fi
        ;;
        sd*)
            skip=0
            iotweak "$x" 512 128 128 0 1
        ;;
        dm*)
            skip=1
            iotweak "$x" 256 128 128 2 1
        ;;
        loop*)
            skip=1
            iotweak "$x" 128 32 64 2 1
        ;;
        zram*)
            skip=1
            iotweak "$x" 64 16 0 2 1
        ;;
    esac
done

}

#===================================================#

# Module 5: Kernel modules toggles

M5(){

local x sys

if [ -d "/sys/kernel/tracing" ]; then
    sys="/sys/kernel/tracing"
elif [ -d "/sys/kernel/debug/tracing" ]; then
    sys="/sys/kernel/debug/tracing"
else
    return 0
fi

wrc "$sys/tracing_on" "0"
wrc "$sys/trace" "0"
wrc "$sys/events/enable" "0"

if [ -d "$sys/instances" ]; then
    for x in "$sys"/instances/*; do
        [ -d "$x" ] || continue
        wrc "$x/tracing_on" "0"
        wrc "$x/events/enable" "0"
    done
fi

}

#===================================================#

# Module 8: SoC topology aware process and interrupt rescheduling

M8(){
local _m8_t0="" _m8_prev="" _m8_now="" _m8_d_step _m8_d_tot

if [ "${debug:-0}" -eq 1 ]; then
    [ -z "$_TIME_MODE" ] && _compat_init
    _time_read
    _m8_t0="$_t_now"
    _m8_prev="$_m8_t0"
fi

_m8_tick() {
    if [ "${debug:-0}" -eq 1 ]; then
        _time_read
        _m8_now="$_t_now"
        _m8_d_step="$(_time_diff_ms "$_m8_prev" "$_m8_now")"
        _m8_d_tot="$(_time_diff_ms "$_m8_t0" "$_m8_now")"
        if [ "${dump:-0}" -eq 1 ]; then
            printf 'M8 [%s]: %s ms (total: %s ms)\n' "$1" "$_m8_d_step" "$_m8_d_tot" >> "$dpath"
        else
            printf 'M8 [%s]: %s ms (total: %s ms)\n' "$1" "$_m8_d_step" "$_m8_d_tot"
        fi
        _m8_prev="$_m8_now"
    fi
}

cpumask_hex() {
    local mask=0 bit c i out="" d
    local _digits="0123456789abcdef" _pre

    for c in $1; do
        bit=1
        i=0
        while [ "$i" -lt "$c" ]; do
            bit=$((bit * 2))
            i=$((i + 1))
        done
        mask=$((mask + bit))
    done

    if [ "$mask" -eq 0 ]; then
        out="0"
    else
        while [ "$mask" -gt 0 ]; do
            d=$((mask % 16))
            _pre="$_digits"
            i=0
            while [ "$i" -lt "$d" ]; do
                _pre="${_pre#?}"
                i=$((i + 1))
            done
            out="${_pre%"${_pre#?}"}$out"
            mask=$((mask / 16))
        done
    fi

    printf '%s\n' "$out"
}

cpus_to_range() {
    local start="" prev="" cur out=""
    for cur in $1; do
        if [ -z "$start" ]; then
            start="$cur"
            prev="$cur"
        elif [ "$cur" -eq $((prev + 1)) ]; then
            prev="$cur"
        else
            if [ "$start" -eq "$prev" ]; then
                out="${out:+$out,}$start"
            else
                out="${out:+$out,}$start-$prev"
            fi
            start="$cur"
            prev="$cur"
        fi
    done
    if [ -n "$start" ]; then
        if [ "$start" -eq "$prev" ]; then
            out="${out:+$out,}$start"
        else
            out="${out:+$out,}$start-$prev"
        fi
    fi
    printf '%s' "$out"
}

# Step 1: SoC Topology & Scheduler Capabilities Discovery (on-demand)
local cpu_base="/sys/devices/system/cpu"
local tc=0 cl="" HAS_CPUSET=0 CPUSET_ROOT="" CPUSET_FILE="cpuset.cpus"
local NC=0 CLUSTERS="" WEAK="" MID="" STRONG=""
local ECO_CORES="" MID_CORES="" POWER_CORES=""
local ECO_MASK="" POWER_MASK=""
local min_freq=0 max_freq=0 ONLINE_CPUS="" ALL_CPUS="" CPU_FREQS=""
local cpu cid cluster freq first_cpu prev_freq on_val i=0
local cg_root group max_cid=0 was_off_list="" on_path freq_path
local restored_on

_m8_tick "1. Vars init"

[ -d "$cpu_base" ] || { echo "M8_ABORT: cpu_base"; return 0; }

for cg_root in /dev/cpuset /sys/fs/cgroup/cpuset /sys/fs/cgroup /sys/fs/cgroup/cpu /dev/cpuctl; do
    [ -d "$cg_root" ] || continue
    for group in top-app foreground system background; do
        if [ -e "$cg_root/$group/cpus" ]; then
            CPUSET_ROOT="$cg_root"
            CPUSET_FILE="cpus"
            HAS_CPUSET=1
            break
        elif [ -e "$cg_root/$group/cpuset.cpus" ]; then
            CPUSET_ROOT="$cg_root"
            CPUSET_FILE="cpuset.cpus"
            HAS_CPUSET=1
            break
        fi
    done
    [ "$HAS_CPUSET" -eq 1 ] && break
done

# Discover highest CPU index for numeric ordering (avoids cpu10 before cpu2)
for cpu in "$cpu_base"/cpu[0-9]*; do
    [ -d "$cpu" ] || continue
    cid="${cpu##*cpu}"
    case "$cid" in ''|*[!0-9]*) continue ;; esac
    [ "$cid" -gt "$max_cid" ] && max_cid="$cid"
done

cid=0
while [ "$cid" -le "$max_cid" ]; do
    cpu="$cpu_base/cpu$cid"
    if [ -d "$cpu" ]; then
        tc=$((tc + 1))
        ALL_CPUS="${ALL_CPUS:+$ALL_CPUS }$cid"
        on_val=1
        on_path="$cpu/online"
        [ -r "$on_path" ] && read -r on_val < "$on_path" 2>/dev/null
        case "$on_val" in
            0) was_off_list="${was_off_list:+$was_off_list }$cid" ;;
            *) ONLINE_CPUS="${ONLINE_CPUS:+$ONLINE_CPUS }$cid" ;;
        esac
    fi
    cid=$((cid + 1))
done

# Read max frequency for all CPUs; temporarily online offline CPUs only if freq is unreadable/0
cluster="" freq=0 first_cpu="" prev_freq=""
for cid in $ALL_CPUS; do
    freq=0
    freq_path="$cpu_base/cpu$cid/cpufreq/cpuinfo_max_freq"
    [ -r "$freq_path" ] && read -r freq < "$freq_path" 2>/dev/null
    case "$freq" in ''|*[!0-9]*) freq=0 ;; esac

    if [ "$freq" -eq 0 ]; then
        case " $was_off_list " in
            *" $cid "*)
                on_path="$cpu_base/cpu$cid/online"
                if [ -e "$on_path" ]; then
                    chmod 644 "$on_path" 2>/dev/null
                    printf '1\n' > "$on_path" 2>/dev/null
                    chmod 444 "$on_path" 2>/dev/null
                    _compat_sleep 0.01
                    [ -r "$freq_path" ] && read -r freq < "$freq_path" 2>/dev/null
                    case "$freq" in ''|*[!0-9]*) freq=0 ;; esac
                    chmod 644 "$on_path" 2>/dev/null
                    printf '0\n' > "$on_path" 2>/dev/null
                    chmod 444 "$on_path" 2>/dev/null
                fi
                ;;
        esac
    fi

    CPU_FREQS="$CPU_FREQS
$cid $freq"

    if [ -z "$cluster" ]; then
        cluster="$cid" ; prev_freq="$freq"
    elif [ "$freq" = "$prev_freq" ]; then
        cluster="$cluster $cid"
    else
        CLUSTERS="${CLUSTERS:+$CLUSTERS
}$cluster"
        cl="${cl:+$cl|}$cluster"
        NC=$((NC + 1)) ; cluster="$cid" ; prev_freq="$freq"
    fi
done
[ -n "$cluster" ] && CLUSTERS="${CLUSTERS:+$CLUSTERS
}$cluster" && cl="${cl:+$cl|}$cluster" && NC=$((NC + 1))

# Fallback to ALL_CPUS if ONLINE_CPUS ended up empty
[ -z "$ONLINE_CPUS" ] && ONLINE_CPUS="$ALL_CPUS"

if [ "$NC" -eq 1 ]; then
    WEAK="$CLUSTERS" ; STRONG="$CLUSTERS"
else
    OLDIFS="$IFS" ; IFS='
'
    i=0
    for cluster in $CLUSTERS; do
        first_cpu="${cluster%% *}"
        freq="${CPU_FREQS#*"
$first_cpu "}"
        freq="${freq%%
*}"
        freq=${freq:-0}
        if [ "$i" -eq 0 ]; then
            min_freq="$freq" ; max_freq="$freq" ; WEAK="$cluster" ; STRONG="$cluster"
        else
            [ "$freq" -lt "$min_freq" ] && min_freq="$freq" && WEAK="$cluster"
            [ "$freq" -gt "$max_freq" ] && max_freq="$freq" && STRONG="$cluster"
        fi
        i=$((i + 1))
    done
    IFS="$OLDIFS"
fi

if [ "$NC" -ge 3 ]; then
    OLDIFS="$IFS" ; IFS='
'
    for cluster in $CLUSTERS; do
        if [ "$cluster" != "$WEAK" ] && [ "$cluster" != "$STRONG" ]; then
            MID="${MID:+$MID }$cluster"
        fi
    done
    IFS="$OLDIFS"
fi

ECO_CORES="$WEAK"
MID_CORES="$MID"
POWER_CORES="${MID_CORES:+$MID_CORES }$STRONG"

[ -n "$ECO_CORES" ] && ECO_MASK="$(cpumask_hex "$ECO_CORES")"
[ -n "$POWER_CORES" ] && POWER_MASK="$(cpumask_hex "$POWER_CORES")"

[ -z "$POWER_MASK" ] && POWER_MASK="$ECO_MASK"
[ -z "$ECO_MASK" ] && { echo "M8_ABORT: ECO_MASK empty (ONLINE=$ONLINE_CPUS | CLUSTERS=$CLUSTERS)"; return 0; }

_m8_tick "2. Step 1 (SoC & cpuset=$HAS_CPUSET)"

# Step 2: Process Cgroup Target Validation (within CPUSET_ROOT)
local HAS_CPUSET_PROCS=0 CPUSET_PROC_FILE=""

if [ "$HAS_CPUSET" -eq 1 ] && [ -n "$CPUSET_ROOT" ]; then
    for group in foreground background top-app; do
        if [ -e "$CPUSET_ROOT/$group/cgroup.procs" ]; then
            CPUSET_PROC_FILE="cgroup.procs"
            HAS_CPUSET_PROCS=1
            break
        elif [ -e "$CPUSET_ROOT/$group/tasks" ]; then
            CPUSET_PROC_FILE="tasks"
            HAS_CPUSET_PROCS=1
            break
        fi
    done
fi

_m8_tick "3. Step 2 (Cpuset procs=$HAS_CPUSET_PROCS:$CPUSET_PROC_FILE)"

# Step 3: Process and Interrupt Priority Segregation
local PROCESS_TABLE POWER_PROCESS_PIDS="" ECO_PROCESS_PIDS=""
PROCESS_TABLE="$(_compat_ps)"

[ -n "$PROCESS_TABLE" ] || { echo "M8_ABORT: PROCESS_TABLE empty"; return 0; }

local CRITICAL_RE='^(surfaceflinger|system_server|inputflinger|renderengine|hwcomposer|gpuservice|systemui|com\.android\.systemui|audioserver|cameraserver|mediaserver|drmserver|keystore2|lmkd|servicemanager|vold|zygote|zygote64)$'
local GRAPHICS_RE='^(android\.hardware\.graphics|vendor\.qti\.hardware\.display|mdss_|dsi_|kgsl_3d|dpu_|sde_|mdp_|goodix|synaptics)'
local MEDIA_RE='^(android\.hardware\.camera|android\.hardware\.media|msm_vidc|vidc_|venus_|cam_server|csid_|csiphy_)'
local ECO_PATTERNS='^(logd|statsd|traced|perfetto|dumpsys|bugreport|dex2oat|dex2oat32|dex2oat64|idmap2d|installd|mdnsd|wpa_supplicant)$'

POWER_PROCESS_PIDS="$(printf '%s\n' "$PROCESS_TABLE" | awk -v r1="$CRITICAL_RE" -v r2="$GRAPHICS_RE" -v r3="$MEDIA_RE" '
    $2 !~ /^\[/ && $2 !~ /^com\./ && ($2 ~ r1 || $2 ~ r2 || $2 ~ r3) {printf "%s ", $1}
    $2 == "com.android.systemui" {printf "%s ", $1}
')"
ECO_PROCESS_PIDS="$(printf '%s\n' "$PROCESS_TABLE" | awk -v re="$ECO_PATTERNS" '
    $2 !~ /^\[/ && $2 ~ re {printf "%s ", $1}
')"

_m8_tick "4. Step 3 (Process scan)"

# Step 4: Perform writes using variables produced on Steps 1-3

_m8_affinity() {
	local total_online=0 power_count=0
	local ALL_RANGE="" FG_RANGE="" ECO_RANGE="" BG_RANGE=""
	local FG_CORES="" BG_CORES="" HOMOG_ECO=""
	local c i=0 limit=0 grp pid
	local VALID_POWER_PIDS="" VALID_ECO_PIDS=""

	set -- $ALL_CPUS
	total_online=$#
	[ "$total_online" -gt 0 ] || return 0

	if [ "${NC:-1}" -eq 1 ]; then
		limit=$(( (total_online * 3) / 4 ))
		[ "$limit" -lt 1 ] && limit=1
		i=0
		for c in $ALL_CPUS; do
			HOMOG_ECO="${HOMOG_ECO:+$HOMOG_ECO }$c"
			i=$((i + 1))
			[ "$i" -ge "$limit" ] && break
		done
		ECO_RANGE="$(cpus_to_range "$HOMOG_ECO")"
		FG_RANGE="$(cpus_to_range "$ALL_CPUS")"
	else
		ECO_RANGE="$(cpus_to_range "$ECO_CORES")"

		set -- $POWER_CORES
		power_count=$#
		if [ "$power_count" -ge 2 ]; then
			limit=$((total_online - 1))
			i=0
			for c in $ALL_CPUS; do
				FG_CORES="${FG_CORES:+$FG_CORES }$c"
				i=$((i + 1))
				[ "$i" -ge "$limit" ] && break
			done
			FG_RANGE="$(cpus_to_range "$FG_CORES")"
		else
			FG_RANGE="$(cpus_to_range "$ALL_CPUS")"
		fi
	fi

	ALL_RANGE="$(cpus_to_range "$ALL_CPUS")"

	if [ "$total_online" -le 4 ]; then
		limit=1
	else
		limit=2
	fi
	i=0
	for c in $ALL_CPUS; do
		BG_CORES="${BG_CORES:+$BG_CORES }$c"
		i=$((i + 1))
		[ "$i" -ge "$limit" ] && break
	done
	BG_RANGE="$(cpus_to_range "$BG_CORES")"

	if [ "${HAS_CPUSET:-0}" -eq 1 ] && [ -n "$CPUSET_ROOT" ]; then
		_set_cpuset_grp() {
			local target="$CPUSET_ROOT/$1/$CPUSET_FILE" prev="" after=""
			[ -e "$target" ] || return 0
			read -r prev < "$target" 2>/dev/null
			[ -n "$prev" ] || return 0
			[ "$prev" = "$2" ] && return 0

			wrs "$target" "$2"

			if [ "${dryrun:-0}" -eq 0 ]; then
				read -r after < "$target" 2>/dev/null
				if [ -z "$after" ]; then
					printf '%s' "$prev" > "$target" 2>/dev/null
				fi
			fi
		}

		if [ -n "$ALL_RANGE" ]; then
			for grp in top-app boost-app; do
				_set_cpuset_grp "$grp" "$ALL_RANGE"
			done
		fi

		if [ -n "$FG_RANGE" ]; then
			for grp in foreground h-foreground camera-daemon; do
				_set_cpuset_grp "$grp" "$FG_RANGE"
			done
		fi

		if [ -n "$ECO_RANGE" ]; then
			for grp in system-background h-background; do
				_set_cpuset_grp "$grp" "$ECO_RANGE"
			done
		fi

		if [ -n "$BG_RANGE" ]; then
			for grp in background restricted; do
				_set_cpuset_grp "$grp" "$BG_RANGE"
			done
		fi

		if [ "${HAS_CPUSET_PROCS:-0}" -eq 1 ] && [ -n "$CPUSET_PROC_FILE" ]; then
			for pid in $POWER_PROCESS_PIDS; do
				[ -d "/proc/$pid" ] && VALID_POWER_PIDS="${VALID_POWER_PIDS:+$VALID_POWER_PIDS }$pid"
			done
			[ -n "$VALID_POWER_PIDS" ] && [ -e "$CPUSET_ROOT/foreground/$CPUSET_PROC_FILE" ] && \
				wrs_list "$CPUSET_ROOT/foreground/$CPUSET_PROC_FILE" $VALID_POWER_PIDS

			for pid in $ECO_PROCESS_PIDS; do
				[ -d "/proc/$pid" ] && VALID_ECO_PIDS="${VALID_ECO_PIDS:+$VALID_ECO_PIDS }$pid"
			done
			[ -n "$VALID_ECO_PIDS" ] && [ -e "$CPUSET_ROOT/background/$CPUSET_PROC_FILE" ] && \
				wrs_list "$CPUSET_ROOT/background/$CPUSET_PROC_FILE" $VALID_ECO_PIDS
		fi

	elif command -v taskset >/dev/null 2>&1 && [ -n "$BG_CORES" ]; then
		local BG_MASK
		BG_MASK="$(cpumask_hex "$BG_CORES")"
		if [ -n "$BG_MASK" ]; then
			for pid in $ECO_PROCESS_PIDS; do
				[ -d "/proc/$pid" ] && taskset -p "$BG_MASK" "$pid" >/dev/null 2>&1
			done
		fi
	fi
}

# Step 5: IRQ affinities (POWER takes precedence; overlapping IRQs excluded from ECO)
_m8_irq() {
	local IRQ_POWER_PATTERN='modem|thermal|charger|touch|ts_|input|mdss|dsi|drm|kgsl|gpu|adreno|display|vsync|dpu|camera|cam_|video'
	local IRQ_ECO_PATTERN='wlan|wifi|ath|ipa|net|usb|ufs|mmc|sdhci|block|scsi|spi|i2c|uart|spmi|pmic'
	local irq_pairs kind irq

	if [ -r "/proc/interrupts" ]; then
		irq_pairs="$(awk -v rp="$IRQ_POWER_PATTERN" -v re="$IRQ_ECO_PATTERN" '
			$1 ~ /^[0-9]+:$/ {
				id = $1; sub(/:/, "", id)
				if ($0 ~ rp)      print "P:" id
				else if ($0 ~ re) print "E:" id
			}
		' /proc/interrupts)"

		for irq in $irq_pairs; do
			kind="${irq%%:*}"
			irq="${irq#*:}"
			[ -e "/proc/irq/$irq/smp_affinity" ] || continue
			if [ "$kind" = "P" ]; then
            wrc "/proc/irq/$irq/smp_affinity" "$POWER_MASK"
        else
            wrc "/proc/irq/$irq/smp_affinity" "$ECO_MASK"
        fi
		done
	fi
}

# Step 6: Network RPS/XPS
_m8_net() {
	local iface q carrier net_nodes=""
	[ -n "$ECO_MASK" ] || return 0

	for iface in /sys/class/net/wlan* /sys/class/net/rmnet_data0 /sys/class/net/rmnet_data1 /sys/class/net/rmnet_data2 /sys/class/net/rmnet_data3 /sys/class/net/rmnet_data4 /sys/class/net/rmnet_ipa0 /sys/class/net/eth* /sys/class/net/rndis* /sys/class/net/usb*; do
		[ -d "$iface/queues" ] || continue
		case "${iface##*/}" in
			eth*|rndis*|usb*)
				[ -r "$iface/carrier" ] && read -r carrier < "$iface/carrier" 2>/dev/null
				[ "$carrier" = "1" ] || continue
				;;
		esac
		for q in "$iface"/queues/rx-*; do
			[ -e "$q/rps_cpus" ] && net_nodes="${net_nodes:+$net_nodes }$q/rps_cpus"
		done
		for q in "$iface"/queues/tx-*; do
			[ -e "$q/xps_cpus" ] && net_nodes="${net_nodes:+$net_nodes }$q/xps_cpus"
		done
	done

	[ -n "$net_nodes" ] || return 0
	wrs_batch "$ECO_MASK" $net_nodes
}

# Step 7: Priority Boost
_m8_prio() {
	[ -n "$POWER_PROCESS_PIDS" ] && _compat_renice -10 $POWER_PROCESS_PIDS
	[ -n "$ECO_PROCESS_PIDS" ] && _compat_renice 5 $ECO_PROCESS_PIDS
}

_m8_tick "5. Subfuncs defined"

if [ "${dump:-0}" -eq 1 ]; then
    _m8_affinity
    _m8_tick "6a. _m8_affinity"
    _m8_irq
    _m8_tick "6b. _m8_irq"
    _m8_net
    _m8_tick "6c. _m8_net"
    _m8_prio
    _m8_tick "6d. _m8_prio"
else
    _m8_affinity
    _m8_irq
    _m8_net
    _m8_prio
fi

unset _m8_t0 _m8_prev _m8_now _m8_d_step _m8_d_tot cpu_base tc cl HAS_CPUSET CPUSET_ROOT CPUSET_FILE \
      NC CLUSTERS WEAK MID STRONG ECO_CORES MID_CORES POWER_CORES \
      ECO_MASK POWER_MASK min_freq max_freq ONLINE_CPUS ALL_CPUS CPU_FREQS \
      cpu cid cluster freq first_cpu prev_freq on_val i max_cid was_off_list on_path freq_path \
      restored_on HAS_CPUSET_PROCS CPUSET_PROC_FILE cg_root group PROCESS_TABLE \
      POWER_PROCESS_PIDS ECO_PROCESS_PIDS CRITICAL_RE GRAPHICS_RE \
      MEDIA_RE ECO_PATTERNS
}

#============= START VARS =================#

marker="/data/lastrun_$scriptname"

if [ "${dryrun:-0}" -eq 0 ]; then
    date > "$marker"
fi
unset marker

#=DUMP=AND=DRY=RUN=START============================#

have=""
if [ "${dump:-0}" -eq 1 ]; then
    [ "${dryrun:-0}" -eq 0 ] && have="have" || have="have not"
    dpath="/data/$scriptname"
    for x in "$dpath"*; do
        [ -f "$x" ] && rm -f "$x"
    done
    _d_stamp="$(date +%Y-%m-%d 2>/dev/null)"
    case "$_d_stamp" in
        [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
        *) _d_stamp="unknown" ;;
    esac
    dpath="$dpath-$_d_stamp.txt"
    unset x _d_stamp
    printf 'The dump file is located in: %s. The values %s been applied because dryrun=%s.\n' "$dpath" "$have" "${dryrun:-0}"
fi
unset have

# 1. Leitura at�mica (popula $_v com prote�ao contra truncamento em /proc/sys)
_io_read() {
    _v=""
    [ -r "$1" ] || return 1
    case "$1" in
        /proc/sys/*) _v="$(cat "$1" 2>/dev/null)" ;;
        *) IFS= read -r _v < "$1" 2>/dev/null ;;
    esac
}

# 2. Mudan�a de permissao para abrir
_io_open() {
    [ "${dryrun:-0}" -eq 0 ] || return 0
    chmod 644 "$1" 2>/dev/null
}

# 3. Escrita real no n�
_io_write() {
    [ "${dryrun:-0}" -eq 0 ] || return 0
    if ! printf '%s\n' "$2" > "$1" 2>/dev/null; then
        if [ "${3:-0}" -eq 1 ]; then
            if [ "${dump:-0}" -eq 1 ]; then
                printf '%s - ERROR writing %s to %s\n\n' "$4" "$2" "$1" >> "$dpath"
            else
                printf 'ERROR: writing %s to %s.\n' "$2" "$1" >&2
            fi
        fi
        return 1
    fi
}

# 4. Mudan�a de permissao para fechar
_io_close() {
    [ "${dryrun:-0}" -eq 0 ] || return 0
    chmod 444 "$1" 2>/dev/null
}

# Auxiliar de registro (dump / dryrun)
_io_log() {
    if [ "${dump:-0}" -eq 1 ]; then
        printf '%s - A: %s = %s\n%s - B: %s = %s%s\n\n' "$1" "$2" "$_v" "$1" "$2" "$3" "$4" >> "$dpath"
    elif [ "${dryrun:-0}" -eq 1 ]; then
        printf '%-3s: %s > %s\n' "$1" "$3" "$2"
    fi
}

# Fun�oes p�blicas compostas pelos 4 blocos
wr() {
    [ -e "$1" ] || return 0
    [ "${dump:-0}" -eq 1 ] && _io_read "$1"
    _io_log "WR" "$1" "$2" ""
    _io_write "$1" "$2" 1 "WR"
}

wrs() {
    [ -e "$1" ] || return 0
    [ "${dump:-0}" -eq 1 ] && _io_read "$1"
    _io_log "WRS" "$1" "$2" ""
    _io_write "$1" "$2" 0 "WRS"
}

wrc() {
    [ -e "$1" ] || return 0
    if [ "${dump:-0}" -eq 1 ] || [ "${dryrun:-0}" -eq 0 ]; then
        _io_read "$1" || return 0
    fi
    if [ "${dump:-0}" -eq 0 ] && [ "${dryrun:-0}" -eq 1 ]; then
        _io_log "WRC" "$1" "$2" ""
    elif [ "$_v" != "$2" ]; then
        _io_log "WRC" "$1" "$2" ""
        _io_write "$1" "$2" 0 "WRC"
    else
        _io_log "WRC" "$1" "$2" " (no write)"
    fi
}

wrl() {
    [ -e "$1" ] || return 0
    [ "${dump:-0}" -eq 1 ] && _io_read "$1"
    _io_log "WRL" "$1" "$2" ""
    _io_open "$1" && _io_write "$1" "$2" 0 "WRL" && _io_close "$1"
}

wrcmd() {
    local v=""
    if [ "${dump:-0}" -eq 1 ] || [ "${dryrun:-0}" -eq 1 ]; then
        v=$(eval "$2" 2>/dev/null)
        if [ "${dump:-0}" -eq 1 ]; then
            printf 'WRCMD - A: %s\nWRCMD - B: %s\n\n' "$v" "$1" >> "$dpath"
        else
            printf 'WRCMD - A: %s\nWRCMD - B: %s\n' "$v" "$1"
        fi
    fi
    if [ "${dryrun:-0}" -eq 0 ]; then
        eval "$1" >/dev/null 2>&1 || {
            [ "${dump:-0}" -eq 1 ] && printf 'WRCMD - ERROR executing: %s\n\n' "$1" >> "$dpath"
        }
    fi
}

# Escrita silenciosa em lote para listas de n�s com o mesmo valor (ex: IRQs, filas RPS/XPS)
wrs_batch() {
    local val="$1" path
    shift
    [ "$#" -gt 0 ] || return 0

    if [ "${dump:-0}" -eq 1 ]; then
        {
            for path in "$@"; do
                [ -e "$path" ] || continue
                _io_read "$path"
                printf 'WRS - A: %s = %s\nWRS - B: %s = %s\n\n' "$path" "$_v" "$path" "$val"
                _io_write "$path" "$val" 0 "WRS"
            done
        } >> "$dpath"
    elif [ "${dryrun:-0}" -eq 1 ]; then
        for path in "$@"; do
            [ -e "$path" ] || continue
            printf 'WRS: %s > %s\n' "$val" "$path"
        done
    else
        for path in "$@"; do
            [ -e "$path" ] && printf '%s\n' "$val" > "$path" 2>/dev/null
        done
    fi
}

# Escrita silenciosa de m�ltiplos valores (ex: lista de PIDs) em um �nico alvo (ex: cgroup.procs / tasks)
wrs_list() {
    local path="$1" item
    shift
    [ -e "$path" ] || return 0
    [ "$#" -gt 0 ] || return 0

    if [ "${dump:-0}" -eq 1 ]; then
        {
            printf 'WRS_LIST -> %s (%d itens): %s\n\n' "$path" "$#" "$*"
            if [ "${dryrun:-0}" -eq 0 ]; then
                for item in "$@"; do
                    printf '%s\n' "$item" > "$path" 2>/dev/null
                done
            fi
        } >> "$dpath"
    elif [ "${dryrun:-0}" -eq 1 ]; then
        printf 'WRS_LIST: [%s] > %s\n' "$*" "$path"
    else
        for item in "$@"; do
            printf '%s\n' "$item" > "$path" 2>/dev/null
        done
    fi
}

#=DUMP=AND=DRY=RUN=END==============================#

#=COMPAT=START======================================#
_TIME_MODE=""
_t_now=""
_HAS_SLEEP_DEC=0
_HAS_USLEEP=0
_HAS_MNTPT=0
_PS_MODE=""
_RENICE_MODE=""

_compat_init() {
    local _probe _ar64

    # TIME() mode: ms (1 ms) -> /proc/uptime (10 ms) -> s (1 s)
    _probe="$(date +%s%3N 2>/dev/null)"
    case "$_probe" in ''|*[!0-9]*) _probe="" ;; esac
    if [ -n "$_probe" ]; then
        _ar64="$( (printf '%s' "$((1000000000000 + 1))") 2>/dev/null )"
        [ "$_ar64" = "1000000000001" ] && _TIME_MODE="ms"
    fi
    if [ -z "$_TIME_MODE" ]; then
        if [ -r /proc/uptime ]; then
            _TIME_MODE="uptime"
        else
            _TIME_MODE="s"
        fi
    fi

    # sleep decimal vs usleep
    sleep 0.001 >/dev/null 2>&1 && _HAS_SLEEP_DEC=1
    command -v usleep >/dev/null 2>&1 && _HAS_USLEEP=1

    # mountpoint -q
    mountpoint -q / >/dev/null 2>&1 && _HAS_MNTPT=1

    # ps -A -o PID= -o COMM=
    if ps -A -o PID= -o COMM= >/dev/null 2>&1; then
        _PS_MODE="posix"
    else
        _PS_MODE="proc"
    fi

    # renice flag syntax
    if command -v renice >/dev/null 2>&1; then
        if renice -n 0 -p "$$" >/dev/null 2>&1; then
            _RENICE_MODE="gnu"
        elif renice 0 "$$" >/dev/null 2>&1; then
            _RENICE_MODE="bsd"
        fi
    fi
}

_compat_sleep() {
    local _s="$1" _int _frac _us
    if [ "${_HAS_SLEEP_DEC:-0}" -eq 1 ]; then
        sleep "$_s" 2>/dev/null
    elif [ "${_HAS_USLEEP:-0}" -eq 1 ]; then
        case "$_s" in
            *.*)
                _int="${_s%%.*}"
                _frac="${_s#*.}000000"
                _frac="${_frac%"${_frac#??????}"}"
                while [ "${_frac#0}" != "$_frac" ]; do
                    _frac="${_frac#0}"
                done
                [ -z "$_frac" ] && _frac="0"
                _us="$(( ${_int:-0} * 1000000 + _frac ))"
                ;;
            *)
                _us="$(( ${_s:-0} * 1000000 ))"
                ;;
        esac
        usleep "$_us" 2>/dev/null
    else
        sleep 1 2>/dev/null
    fi
}

_compat_mntpt() {
    local _mp="$1" _mdev _mpath _mrest
    if [ "${_HAS_MNTPT:-0}" -eq 1 ]; then
        mountpoint -q "$_mp" >/dev/null 2>&1
        return $?
    fi
    [ -r /proc/mounts ] || return 1
    while read -r _mdev _mpath _mrest; do
        [ "$_mpath" = "$_mp" ] && return 0
    done < /proc/mounts
    return 1
}

_compat_ps() {
    local _p _pid _comm
    if [ "$_PS_MODE" = "posix" ]; then
        ps -A -o PID= -o COMM= 2>/dev/null
        return $?
    fi
    for _p in /proc/[0-9]*; do
        [ -r "$_p/comm" ] || continue
        IFS= read -r _comm < "$_p/comm" 2>/dev/null || continue
        _pid="${_p#/proc/}"
        printf '%s %s\n' "$_pid" "$_comm"
    done
}

_compat_renice() {
    local _prio="$1" _pid
    shift
    [ "$#" -gt 0 ] || return 0
    case "$_RENICE_MODE" in
        gnu) renice -n "$_prio" -p "$@" >/dev/null 2>&1 ;;
        bsd)
            for _pid in "$@"; do
                renice "$_prio" "$_pid" >/dev/null 2>&1
            done
            ;;
    esac
}

_time_read() {
    local _up _idle _s _cs
    case "$_TIME_MODE" in
        ms)
            _t_now="$(date +%s%3N 2>/dev/null)"
            case "$_t_now" in ''|*[!0-9]*) _t_now="0" ;; esac
            ;;
        uptime)
            if read -r _up _idle < /proc/uptime 2>/dev/null; then
                _s="${_up%%.*}"
                _cs="${_up#*.}"
                [ "$_cs" = "$_up" ] && _cs="0"
                case "$_cs" in
                    ?) _cs="${_cs}0" ;;
                    ??) ;;
                    *) _cs="${_cs%"${_cs#??}"}" ;;
                esac
                case "$_s" in ''|*[!0-9]*) _s="0" ;; esac
                case "$_cs" in ''|*[!0-9]*) _cs="0" ;; esac
                _t_now="$_s $_cs"
            else
                _t_now="0 0"
            fi
            ;;
        *)
            _s="$(date +%s 2>/dev/null)"
            case "$_s" in ''|*[!0-9]*) _s="0" ;; esac
            _t_now="$_s 0"
            ;;
    esac
}

_time_diff_ms() {
    local _t0="$1" _t1="$2"
    local _s0 _c0 _s1 _c1 _ds _dc
    case "$_TIME_MODE" in
        ms)
            case "$_t0" in ''|*[!0-9]*) _t0="0" ;; esac
            case "$_t1" in ''|*[!0-9]*) _t1="0" ;; esac
            printf '%s' "$((_t1 - _t0))"
            ;;
        *)
            set -- $_t0
            _s0="${1:-0}"; _c0="${2:-0}"
            set -- $_t1
            _s1="${1:-0}"; _c1="${2:-0}"
            case "$_c0" in 0*) _c0="${_c0#0}" ;; esac
            case "$_c1" in 0*) _c1="${_c1#0}" ;; esac
            [ -z "$_c0" ] && _c0="0"
            [ -z "$_c1" ] && _c1="0"
            _ds=$((_s1 - _s0))
            _dc=$((_c1 - _c0))
            if [ "$_dc" -lt 0 ]; then
                _ds=$((_ds - 1))
                _dc=$((_dc + 100))
            fi
            if [ "$_ds" -lt 0 ]; then
                printf '0'
            elif [ "$_ds" -eq 0 ]; then
                printf '%s' "$((_dc * 10))"
            elif [ "$_dc" -lt 10 ]; then
                printf '%s0%s0' "$_ds" "$_dc"
            else
                printf '%s%s0' "$_ds" "$_dc"
            fi
            ;;
    esac
}

TIME() {
    local _t0 _t1 _ms
    [ -z "$_TIME_MODE" ] && _compat_init
    _time_read
    _t0="$_t_now"
    "$@"
    _time_read
    _t1="$_t_now"
    _ms="$(_time_diff_ms "$_t0" "$_t1")"
    printf '%s: %s ms\n' "$1" "$_ms"
}

_compat_init
#=COMPAT=END========================================#

#============= END VARS =================#

if [ "${debug:-0}" -eq 1 ]; then
    #( debug_run ) > /sdcard/out
    debug_run
else
    #( main_opt ) > /sdcard/out
    main_opt
fi

unset scriptname dump dryrun debug dpath _v \
      _TIME_MODE _t_now _HAS_SLEEP_DEC _HAS_USLEEP _HAS_MNTPT _PS_MODE _RENICE_MODE
unset -f debug_run main_opt M1 M2 M4 M5 M8 TIME \
    _compat_init _compat_sleep _compat_mntpt _compat_ps _compat_renice \
    _time_read _time_diff_ms \
    apply_sysctl check_mmc_removable iotweak set_iosched \
    _m8_tick cpumask_hex cpus_to_range _m8_affinity _set_cpuset_grp _m8_irq _m8_net _m8_prio \
    _io_read _io_open _io_write _io_close _io_log \
    wr wrs wrc wrl wrcmd wrs_batch wrs_list