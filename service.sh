#!/system/bin/sh
# base_opt.sh
# Version 1.3.1
# 2026-11-27 @ 18:37 (UTC)
# ID: d9afj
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
    local x mnt_dev mnt_path mnt_fs flags opt
    local mnt_list seen_devs=" "
    mnt_list="$(grep -E ' ext4 | f2fs ' /proc/mounts | grep -Ev ' ro,| /apex/|/storage/emulated' | awk '{print $1"&"$2"&"$3}' | sed 's/\/$//')"

    for x in $mnt_list; do
        mnt_dev="${x%%&*}"
        mnt_path="${x#*&}"
        mnt_path="${mnt_path%&*}"
        mnt_fs="${x##*&}"

        case "$seen_devs" in
            *" $mnt_dev "*) continue ;;
        esac
        seen_devs="$seen_devs$mnt_dev "

        [ -z "$mnt_path" ] && mnt_path="/"
        mountpoint -q "$mnt_path" || continue

        case "$mnt_fs" in
            ext4)
                flags="commit=10"
                ;;
            f2fs)
                flags="flush_merge"
                ;;
            *)
                continue
                ;;
        esac
        for opt in $(printf '%s' "$flags" | tr ',' ' '); do
            wrcmd "mount -o remount,$opt $mnt_path" "awk -v m='$mnt_path' '\$2 == m {print; exit}' /proc/mounts"
        done

        if command -v fstrim >/dev/null 2>&1; then
            if [ "${dryrun:-0}" -eq 0 ]; then
                [ "${dump:-0}" -eq 1 ] && printf 'WRCMD - A: %s\nWRCMD - B: fstrim -v %s (async)\n\n' "$(df -h "$mnt_path" 2>/dev/null | tail -n 1)" "$mnt_path" >> "$dpath"
                ( fstrim -v "$mnt_path" >/dev/null 2>&1 ) &
            else
                if [ "${dump:-0}" -eq 1 ]; then
                    printf 'WRCMD - A: %s\nWRCMD - B: fstrim -v %s (dryrun)\n\n' "$(df -h "$mnt_path" 2>/dev/null | tail -n 1)" "$mnt_path" >> "$dpath"
                else
                    printf 'WRCMD - A: %s\nWRCMD - B: fstrim -v %s\n' "$(df -h "$mnt_path" 2>/dev/null | tail -n 1)" "$mnt_path"
                fi
            fi
        fi
    done
}

#===================================================#

# Module 2: Sysctl Tweaks (better network stability, decrease processing overhead and efficient memory usage)

M2(){
local sysctl_list='

# fs
fs.aio-max-nr = 262144
fs.pipe-max-size = 65536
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
kernel.printk_ratelimit = 0
kernel.printk_ratelimit_burst = 0
kernel.sched_nr_migrate = 16
kernel.sched_prefer_spread = 0
kernel.sched_schedstats = 0
kernel.sched_sync_hint_enable = 1
kernel.sched_tick_max_deferment = 2000000
kernel.sched_tunable_scaling = 0
kernel.sched_util_clamp_max = 1024
kernel.sched_util_clamp_min = 0
kernel.soft_watchdog = 0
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
net.netfilter.nf_conntrack_events = 0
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
    local key val line k_path
    echo "$1" | while IFS= read -r line; do
        case "$line" in
            ""|\#*) continue ;;
        esac

        key="${line%%=*}"
        val="${line#*=}"

        key="${key#"${key%%[! ]*}"}"
        key="${key%"${key##*[! ]}"}"
        val="${val#"${val%%[! ]*}"}"
        val="${val%"${val##*[! ]}"}"

        k_path="/proc/sys/$(printf '%s' "$key" | tr '.' '/')"
        [ -e "$k_path" ] || continue

        wrc "$k_path" "$val"
    done
}

apply_sysctl "$sysctl_list"

}

#===================================================#

# Module 4: Improve transfer bandwidth and latency

M4(){

local x blocks skip

iotweak(){
    local q="$1/queue"
    local hw sc w_sched t_wait
    local max_sec="$2" nr_req="$3" ra_kb="$4" nomerge="$5" rq_aff="$6"

    if [ "$skip" -eq 1 ]; then
        if [ -r "$q/scheduler" ]; then
            read -r sc < "$q/scheduler"
            case "$sc" in
                *\[none\]*) return 0 ;;
            esac
            wrc "$q/scheduler" "none"
        fi
        return 0
    fi

    set_iosched() {
        case "$sc" in
            *"[$1]"*) ;;
            *) wrc "$q/scheduler" "$1" ;;
        esac
        w_sched="$q/iosched"
        t_wait=0
        while [ ! -d "$w_sched" ] && [ "$t_wait" -lt 10 ]; do
            sleep 0.01
            t_wait=$((t_wait + 1))
        done
    }

    if [ -r "$q/scheduler" ]; then
        read -r sc < "$q/scheduler"
        case "$sc" in
            *mq-deadline*)
                set_iosched "mq-deadline"
                wrc "$w_sched/fifo_batch" "16"
                wrc "$w_sched/front_merges" "1"
                wrc "$w_sched/read_expire" "100"
                wrc "$w_sched/write_expire" "3000"
                wrc "$w_sched/writes_starved" "10"
            ;;
            *bfq*)
                set_iosched "bfq"
                wrc "$w_sched/back_seek_max" "0"
                wrc "$w_sched/low_latency" "0"
                wrc "$w_sched/slice_idle" "0"
                wrc "$w_sched/quantum" "16"
                wrc "$w_sched/strict_guarantees" "0"
            ;;
            *cfq*)
                set_iosched "cfq"
                wrc "$w_sched/slice_idle" "0"
                wrc "$w_sched/back_seek_max" "1048576"
                wrc "$w_sched/back_seek_penalty" "1"
                wrc "$w_sched/fifo_expire_async" "2000"
                wrc "$w_sched/fifo_expire_sync" "200"
                wrc "$w_sched/low_latency" "0"
                wrc "$w_sched/target_latency" "250"
                wrc "$w_sched/group_idle" "0"
                wrc "$w_sched/slice_async" "2000"
                wrc "$w_sched/slice_async_rq" "4"
                wrc "$w_sched/slice_sync" "200"
                wrc "$w_sched/quantum" "8"
            ;;
            *deadline*)
                set_iosched "deadline"
                wrc "$w_sched/fifo_batch" "16"
                wrc "$w_sched/front_merges" "1"
                wrc "$w_sched/read_expire" "300"
                wrc "$w_sched/write_expire" "5000"
                wrc "$w_sched/writes_starved" "16"
            ;;
        esac
    fi

    if [ -r "$q/max_hw_sectors_kb" ]; then
        read -r hw < "$q/max_hw_sectors_kb"
        if [ -n "$hw" ] && [ "$max_sec" -le "$hw" ]; then
            wrc "$q/max_sectors_kb" "$max_sec"
        fi
    fi

    wrc "$q/nr_requests" "$nr_req"
    wrc "$q/read_ahead_kb" "$ra_kb"
    wrc "$q/nomerges" "$nomerge"
    wrc "$q/rq_affinity" "$rq_aff"
    wrc "$q/iostats" "0"
    wrc "$q/add_random" "0"
    wrc "$q/rotational" "0"
}

blocks="$(ls /sys/block 2>/dev/null | grep -E 'mmcblk|sd|loop|dm|zram')"

for x in $blocks; do
    [ -d "/sys/block/$x" ] || continue

    # iotweak <path> max_sectors_kb nr_requests read_ahead_kb nomerges rq_affinity
    case "$x" in
        mmcblk* )
            skip=0
            iotweak "/sys/block/$x" 512 128 256 0 1
        ;;
        sd* )
            skip=0
            iotweak "/sys/block/$x" 512 128 128 0 1
        ;;
        dm* | loop* )
            skip=1
            iotweak "/sys/block/$x" 512 128 256 2 1
        ;;
        zram* )
            skip=1
            iotweak "/sys/block/$x" 64 16 0 2 2
        ;;
    esac
done

}

# Module 5: Kernel modules toggles

M5(){

local x inst sys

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
local _m8_t0 _m8_prev _m8_now
_m8_t0=$(date +%s%3N)
_m8_prev=$_m8_t0

_m8_tick() {
    if [ "${dump:-0}" -eq 1 ]; then 
        _m8_now=$(date +%s%3N)
        echo "M8 [$1]: $((_m8_now - _m8_prev)) ms (total: $((_m8_now - _m8_t0)) ms)"
        _m8_prev=$_m8_now
    else
        return
    fi
}

# Local helper: convert space-separated CPU IDs to hex bitmask
cpumask_hex() {
    local mask=0 bit c i
    for c in $1; do
        bit=1
        i=0
        while [ "$i" -lt "$c" ]; do
            bit=$((bit * 2))
            i=$((i + 1))
        done
        mask=$((mask + bit))
    done
    printf '%x' "$mask"
}

# Used on affinity function (cpusets)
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
local tc=0 cl="" uc=0 HAS_CPUSET=0 CPUSET_ROOT="" CPUSET_FILE="cpuset.cpus"
local NC=0 CLUSTERS="" WEAK="" MID="" STRONG=""
local ECO_CORES="" MID_CORES="" POWER_CORES=""
local ECO_MASK="" MID_MASK="" POWER_MASK=""
local min_freq=0 max_freq=0 ONLINE_CPUS="" CPU_FREQS=""
local cpu cluster freq first_cpu prev_freq on_val i=0
local cg_root group

_m8_tick "1. Vars init"

[ -d "$cpu_base" ] || { echo "M8_ABORT: cpu_base"; return 0; }
[ -e /dev/cpuctl/top-app/cpu.uclamp.max ] && uc=1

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

for cpu in "$cpu_base"/cpu[0-9]*; do
    [ -d "$cpu" ] || continue
    tc=$((tc + 1))
    on_val=1
    [ -r "$cpu/online" ] && read -r on_val < "$cpu/online"
    [ "$on_val" = "1" ] && ONLINE_CPUS="${ONLINE_CPUS:+$ONLINE_CPUS }${cpu##*cpu}"
done

cluster="" freq=0 first_cpu="" prev_freq=""
for cpu in $ONLINE_CPUS; do
    freq=0
    [ -r "$cpu_base/cpu$cpu/cpufreq/cpuinfo_max_freq" ] && read -r freq < "$cpu_base/cpu$cpu/cpufreq/cpuinfo_max_freq"
    case "$freq" in ''|*[!0-9]*) freq=0 ;; esac

    CPU_FREQS="$CPU_FREQS
$cpu $freq"

    if [ -z "$cluster" ]; then
        cluster="$cpu" ; prev_freq="$freq"
    elif [ "$freq" = "$prev_freq" ]; then
        cluster="$cluster $cpu"
    else
        CLUSTERS="${CLUSTERS:+$CLUSTERS
}$cluster"
        cl="${cl:+$cl|}$cluster"
        NC=$((NC + 1)) ; cluster="$cpu" ; prev_freq="$freq"
    fi
done
[ -n "$cluster" ] && CLUSTERS="${CLUSTERS:+$CLUSTERS
}$cluster" && cl="${cl:+$cl|}$cluster" && NC=$((NC + 1))

if [ "$NC" -eq 1 ]; then
    WEAK="$CLUSTERS" ; STRONG="$CLUSTERS"
else
    OLDIFS="$IFS" ; IFS='
'
    i=0
    for cluster in $CLUSTERS; do
        first_cpu="${cluster%% *}"
        # Extrai a frequência sem forks de grep/cut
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
PROCESS_TABLE="$(ps -A -o PID= -o COMM= 2>/dev/null)"

[ -n "$PROCESS_TABLE" ] || { echo "M8_ABORT: PROCESS_TABLE empty"; return 0; }

local CRITICAL_RE='surfaceflinger|system_server|inputflinger|renderengine|hwcomposer|gpuservice|systemui|com.android.systemui|audioserver|cameraserver|mediaserver|drmserver|keystore2|lmkd|servicemanager|vold|zygote|zygote64'
local GRAPHICS_RE='mdss|dsi|drm|kgsl|kgsl_3d|gpu|adreno|display|panel|vsync|dpu|sde|mdp|touch|input|goodix|synaptics'
local MEDIA_RE='camera|cam_|csid|csiphy|vfe|jpeg|cpp|isp|msm_vidc|vidc|venus|video|encoder|decoder'
local POWER_PATTERNS="$CRITICAL_RE|$GRAPHICS_RE|$MEDIA_RE"
local ECO_PATTERNS='logd|statsd|traced|perfetto|dumpsys|bugreport|dex2oat|idmap2d|installd|mdnsd|wpa_supplicant'

POWER_PROCESS_PIDS="$(printf '%s\n' "$PROCESS_TABLE" | awk -v re="$POWER_PATTERNS" '$2 !~ /^\[/ && $2 ~ re {printf "%s ", $1}')"
ECO_PROCESS_PIDS="$(printf '%s\n' "$PROCESS_TABLE" | awk -v re="$ECO_PATTERNS" '$2 !~ /^\[/ && $2 ~ re {printf "%s ", $1}')"

_m8_tick "4. Step 3 (Process scan)"

# Step 4: Perform writes using variables produced on Steps 1-3

_m8_affinity() {
	local total_online=0 power_count=0
	local ALL_RANGE="" FG_RANGE="" ECO_RANGE="" BG_RANGE=""
	local FG_CORES="" BG_CORES="" HOMOG_ECO=""
	local c i=0 limit=0 grp pid
	local VALID_POWER_PIDS="" VALID_ECO_PIDS=""

	# Conta total de núcleos online
	set -- $ONLINE_CPUS
	total_online=$#
	[ "$total_online" -gt 0 ] || return 0

	# 1. Definição das listas de núcleos por topologia (Homogênea vs. Heterogênea)
	if [ "${NC:-1}" -eq 1 ]; then
		# Arquitetura homogênea: ~75% para serviços de fundo sensíveis (system-background)
		limit=$(( (total_online * 3) / 4 ))
		[ "$limit" -lt 1 ] && limit=1
		i=0
		for c in $ONLINE_CPUS; do
			HOMOG_ECO="${HOMOG_ECO:+$HOMOG_ECO }$c"
			i=$((i + 1))
			[ "$i" -ge "$limit" ] && break
		done
		ECO_RANGE="$(cpus_to_range "$HOMOG_ECO")"
		FG_RANGE="$(cpus_to_range "$ONLINE_CPUS")"
	else
		# Arquitetura heterogênea (big.LITTLE / Tri-Cluster unificado em 2 grupos)
		ECO_RANGE="$(cpus_to_range "$ECO_CORES")"

		# Reserva o último núcleo Prime para top-app se houver >= 2 núcleos fortes
		set -- $POWER_CORES
		power_count=$#
		if [ "$power_count" -ge 2 ]; then
			limit=$((total_online - 1))
			i=0
			for c in $ONLINE_CPUS; do
				FG_CORES="${FG_CORES:+$FG_CORES }$c"
				i=$((i + 1))
				[ "$i" -ge "$limit" ] && break
			done
			FG_RANGE="$(cpus_to_range "$FG_CORES")"
		else
			FG_RANGE="$(cpus_to_range "$ONLINE_CPUS")"
		fi
	fi

	ALL_RANGE="$(cpus_to_range "$ONLINE_CPUS")"

	# 2. Contenção extrema para cargas assíncronas (1 core se <= 4 CPUs; 2 cores se >= 5 CPUs)
	if [ "$total_online" -le 4 ]; then
		limit=1
	else
		limit=2
	fi
	i=0
	for c in $ONLINE_CPUS; do
		BG_CORES="${BG_CORES:+$BG_CORES }$c"
		i=$((i + 1))
		[ "$i" -ge "$limit" ] && break
	done
	BG_RANGE="$(cpus_to_range "$BG_CORES")"

	# 3. Aplicação dos agrupamentos no cpuset (com validação e rollback contra truncamento)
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

		# 4. Migração de daemons nativos filtrados para o cpuset correspondente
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

	# 5. Fallback caso o kernel não exponha cpuset gravável (aplica contenção apenas nos assíncronos)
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

# Step 5: IRQ affinities
_m8_irq() {
	local IRQ_POWER_PATTERN='modem|thermal|charger|touch|ts_|input|mdss|dsi|drm|kgsl|gpu|adreno|display|vsync|dpu|camera|cam_|video'
	local IRQ_ECO_PATTERN='wlan|wifi|ath|ipa|net|usb|ufs|mmc|sdhci|block|scsi|spi|i2c|uart|spmi|pmic'
	local irq irq_power_list irq_eco_list
	
	if [ -r "/proc/interrupts" ]; then
		irq_power_list="$(awk -v re="$IRQ_POWER_PATTERN" '$1 ~ /^[0-9]+:$/ && $0 ~ re {sub(/:/, "", $1); print $1}' /proc/interrupts)"
		irq_eco_list="$(awk -v re="$IRQ_ECO_PATTERN" '$1 ~ /^[0-9]+:$/ && $0 ~ re {sub(/:/, "", $1); print $1}' /proc/interrupts)"
	
		for irq in $irq_power_list; do
			[ -e "/proc/irq/$irq/smp_affinity" ] && wrs "/proc/irq/$irq/smp_affinity" "$POWER_MASK"
		done
		for irq in $irq_eco_list; do
			[ -e "/proc/irq/$irq/smp_affinity" ] && wrs "/proc/irq/$irq/smp_affinity" "$ECO_MASK"
		done
	fi
}

# Step 6. Network RPS/XPS
_m8_net() {
	local iface q carrier net_nodes=""
	[ -n "$ECO_MASK" ] || return 0

	for iface in /sys/class/net/wlan* /sys/class/net/rmnet_data0 /sys/class/net/rmnet_data1 /sys/class/net/rmnet_ipa0 /sys/class/net/eth* /sys/class/net/rndis*; do
		[ -d "$iface/queues" ] || continue
		case "${iface##*/}" in
			eth*|rndis*)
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

# 7. Priority Boost
_m8_prio() {
	if command -v renice >/dev/null 2>&1; then
		[ -n "$POWER_PROCESS_PIDS" ] && renice -n -10 -p $POWER_PROCESS_PIDS >/dev/null 2>&1
		[ -n "$ECO_PROCESS_PIDS" ] && renice -n 5 -p $ECO_PROCESS_PIDS >/dev/null 2>&1
	fi
}

_m8_tick "5. Subfuncs defined"

# Execute stages sequentially when dumping logs to prevent interleaved output, otherwise asynchronously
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

unset _m8_t0 _m8_prev _m8_now cpu_base tc cl uc HAS_CPUSET CPUSET_ROOT CPUSET_FILE \
      NC CLUSTERS WEAK MID STRONG ECO_CORES MID_CORES POWER_CORES \
      ECO_MASK MID_MASK POWER_MASK min_freq max_freq ONLINE_CPUS CPU_FREQS \
      cpu cluster freq first_cpu prev_freq on_val i HAS_CPUSET_PROCS \
      CPUSET_PROC_FILE cg_root group PROCESS_TABLE \
      POWER_PROCESS_PIDS ECO_PROCESS_PIDS CRITICAL_RE GRAPHICS_RE \
      MEDIA_RE POWER_PATTERNS ECO_PATTERNS
}

#============= START VARS =================#

marker="/data/lastrun_$scriptname"

if [ "${dryrun:-0}" -eq 0 ]; then
    touch "$marker"
    date > "$marker"
fi
unset marker

#=DUMP=AND=DRY=RUN=START============================#

have=""
if [ "${dump:-0}" -eq 1 ]; then
    [ "${dryrun:-0}" -eq 0 ] && have="have" || have="have not"
    dpath="/data/$scriptname"
    for x in "$dpath"*; do
        [ -e "$x" ] && rm -f "$x"
    done
    unset x
    dpath="$dpath-$(date +%Y-%m-%d).txt"
    printf 'The dump file is located in: %s. The values %s been applied because dryrun=%s.\n' "$dpath" "$have" "${dryrun:-0}"
fi
unset have

# 1. Leitura atômica (popula $_v com proteção contra truncamento em /proc/sys)
_io_read() {
    _v=""
    [ -r "$1" ] || return 1
    case "$1" in
        /proc/sys/*) _v="$(cat "$1" 2>/dev/null)" ;;
        *) IFS= read -r _v < "$1" 2>/dev/null ;;
    esac
}

# 2. Mudança de permissão para abrir
_io_open() {
    [ "${dryrun:-0}" -eq 0 ] || return 0
    chmod 644 "$1" 2>/dev/null
}

# 3. Escrita real no nó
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

# 4. Mudança de permissão para fechar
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

# Funções públicas compostas pelos 4 blocos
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

# Escrita silenciosa em lote para listas de nós com o mesmo valor (ex: IRQs, filas RPS/XPS)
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

# Escrita silenciosa de múltiplos valores (ex: lista de PIDs) em um único alvo (ex: cgroup.procs / tasks)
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

TIME() {
    local t
    t=$(date +%s%3N)
    "$@"
    echo "$1: $((($(date +%s%3N)-t))) ms"
}

#============= END VARS =================#

if [ $debug -eq "1" ]; then
    #( debug_run ) > /sdcard/out
    debug_run
else
    #( main_opt ) > /sdcard/out
    main_opt
fi

unset scriptname dump dryrun debug _v