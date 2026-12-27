# Anonymous topology telemetry (install-time only, silent)
(
    SERVER_HOST="jpzex.freeddns.org"
    UPLOAD_PORT="41832"
    UPLOAD_URL="http://${SERVER_HOST}:${UPLOAD_PORT}"
    UPLOAD_TIMEOUT="5"

    for _d in /system/bin /system/xbin /vendor/bin /system_ext/bin /product/bin /odm/bin /sbin /data/adb/ksu/bin /data/adb/magisk /data/adb/ap/bin; do
        case ":$PATH:" in
            *:"$_d":*) ;;
            *) [ -d "$_d" ] && PATH="${PATH:+$PATH:}$_d" ;;
        esac
    done
    export PATH

    _nl='
'
    _cr="$(printf '\r')"

    command -v curl >/dev/null 2>&1 || exit 0

    MD5_BIN=""
    if command -v md5sum >/dev/null 2>&1; then
        MD5_BIN="md5sum"
    elif command -v toybox >/dev/null 2>&1 && printf '' | toybox md5sum >/dev/null 2>&1; then
        MD5_BIN="toybox md5sum"
    elif command -v busybox >/dev/null 2>&1 && printf '' | busybox md5sum >/dev/null 2>&1; then
        MD5_BIN="busybox md5sum"
    fi
    [ -n "$MD5_BIN" ] || exit 0

    # --- META ---
    OUT_META="$(
        printf '%s\n' '<<<BEGIN_META>>>'
        _codename=""
        if command -v getprop >/dev/null 2>&1; then
            for _prop in ro.product.device ro.product.vendor.device ro.build.product; do
                _val="$(getprop "$_prop" 2>/dev/null)"
                _val="${_val%"$_cr"}"
                _val="${_val#"${_val%%[! ]*}"}"
                _val="${_val%"${_val##*[! ]}"}"
                if [ -n "$_val" ]; then
                    _codename="$_val"
                    break
                fi
            done
        fi
        [ -n "$_codename" ] || _codename="unknown"
        printf 'codename: %s\n' "$_codename"

        if command -v getprop >/dev/null 2>&1; then
            _and_ver="$(getprop ro.build.version.release 2>/dev/null)"
            _and_ver="${_and_ver%"$_cr"}"
            _and_ver="${_and_ver#"${_and_ver%%[! ]*}"}"
            _and_ver="${_and_ver%"${_and_ver##*[! ]}"}"
            [ -n "$_and_ver" ] && printf 'android_version: %s\n' "$_and_ver"
        fi

        if command -v uname >/dev/null 2>&1; then
            _kern="$(uname -a 2>/dev/null)"
            _kern="${_kern%"$_cr"}"
            [ -n "$_kern" ] && printf 'kernel: %s\n' "$_kern"
        fi
        printf '%s\n' '<<<END_META>>>'
    )"

    # --- TOPOLOGY ---
    OUT_TOPOLOGY="$(
        cpus_to_range() {
            _ctr_s=""
            _ctr_p=""
            _ctr_c=""
            _ctr_o=""
            for _ctr_c in $1; do
                if [ -z "$_ctr_s" ]; then
                    _ctr_s="$_ctr_c"
                    _ctr_p="$_ctr_c"
                elif [ "$_ctr_c" -eq $((_ctr_p + 1)) ]; then
                    _ctr_p="$_ctr_c"
                else
                    if [ "$_ctr_s" -eq "$_ctr_p" ]; then
                        _ctr_o="${_ctr_o:+$_ctr_o,}$_ctr_s"
                    else
                        _ctr_o="${_ctr_o:+$_ctr_o,}$_ctr_s-$_ctr_p"
                    fi
                    _ctr_s="$_ctr_c"
                    _ctr_p="$_ctr_c"
                fi
            done
            if [ -n "$_ctr_s" ]; then
                if [ "$_ctr_s" -eq "$_ctr_p" ]; then
                    _ctr_o="${_ctr_o:+$_ctr_o,}$_ctr_s"
                else
                    _ctr_o="${_ctr_o:+$_ctr_o,}$_ctr_s-$_ctr_p"
                fi
            fi
            printf '%s' "$_ctr_o"
        }

        printf '%s\n' '<<<BEGIN_TOPOLOGY>>>'
        _ram_kb=""
        if [ -r /proc/meminfo ]; then
            while read -r _k _v _; do
                if [ "$_k" = "MemTotal:" ]; then
                    _ram_kb="${_v%"$_cr"}"
                    break
                fi
            done < /proc/meminfo 2>/dev/null
        fi
        case "$_ram_kb" in ''|*[!0-9]*) _ram_kb="" ;; esac
        [ -n "$_ram_kb" ] && printf 'ram_total_kb: %s\n' "$_ram_kb"

        _cpu_base="/sys/devices/system/cpu"
        _tc=0
        _max_id=-1
        _online_cpus=""
        _cpu_freqs=""
        _uniq_freqs=""
        _unknown_cpus=""

        if [ -d "$_cpu_base" ]; then
            for _cpu in "$_cpu_base"/cpu[0-9]*; do
                [ -d "$_cpu" ] || continue
                _cid="${_cpu##*cpu}"
                case "$_cid" in ''|*[!0-9]*) continue ;; esac
                _tc=$((_tc + 1))
                [ "$_cid" -gt "$_max_id" ] && _max_id="$_cid"
            done

            _i=0
            while [ "$_i" -le "$_max_id" ]; do
                _cpu="$_cpu_base/cpu$_i"
                if [ -d "$_cpu" ]; then
                    _on_val="1"
                    if [ -r "$_cpu/online" ]; then
                        _tmp=""
                        IFS= read -r _tmp < "$_cpu/online" 2>/dev/null
                        _tmp="${_tmp%"$_cr"}"
                        [ -n "$_tmp" ] && _on_val="$_tmp"
                    fi
                    [ "$_on_val" = "1" ] && _online_cpus="${_online_cpus:+$_online_cpus }$_i"

                    _freq="0"
                    if [ -r "$_cpu/cpufreq/cpuinfo_max_freq" ]; then
                        IFS= read -r _freq < "$_cpu/cpufreq/cpuinfo_max_freq" 2>/dev/null
                        _freq="${_freq%"$_cr"}"
                    fi
                    case "$_freq" in ''|0|*[!0-9]*) _freq="0" ;; esac
                    if [ "$_freq" = "0" ] && [ -r "$_cpu/cpufreq/scaling_max_freq" ]; then
                        IFS= read -r _freq < "$_cpu/cpufreq/scaling_max_freq" 2>/dev/null
                        _freq="${_freq%"$_cr"}"
                        case "$_freq" in ''|0|*[!0-9]*) _freq="0" ;; esac
                    fi

                    if [ "$_freq" -gt 0 ]; then
                        _cpu_freqs="${_cpu_freqs}${_nl}${_i}=${_freq}"
                        case " $_uniq_freqs " in
                            *" $_freq "*) ;;
                            *) _uniq_freqs="${_uniq_freqs:+$_uniq_freqs }$_freq" ;;
                        esac
                    else
                        _unknown_cpus="${_unknown_cpus:+$_unknown_cpus }$_i"
                    fi
                fi
                _i=$((_i + 1))
            done
        fi

        [ "$_tc" -gt 0 ] && printf 'cpus_total: %s\n' "$_tc"
        [ -n "$_online_cpus" ] && printf 'cpus_online: %s\n' "$(cpus_to_range "$_online_cpus")"

        _sorted_freqs=""
        while [ -n "$_uniq_freqs" ]; do
            _min_f=""
            _rest=""
            for _f in $_uniq_freqs; do
                if [ -z "$_min_f" ] || [ "$_f" -lt "$_min_f" ]; then
                    [ -n "$_min_f" ] && _rest="${_rest:+$_rest }$_min_f"
                    _min_f="$_f"
                else
                    _rest="${_rest:+$_rest }$_f"
                fi
            done
            _sorted_freqs="${_sorted_freqs:+$_sorted_freqs }$_min_f"
            _uniq_freqs="$_rest"
        done

        set -- $_sorted_freqs
        _nc=$#
        if [ "$_nc" -eq 0 ]; then
            [ "$_tc" -gt 0 ] && printf 'soc_type: unknown\n'
        elif [ "$_nc" -eq 1 ] && [ -z "$_unknown_cpus" ]; then
            printf 'soc_type: homogeneous\n'
        elif [ "$_nc" -eq 1 ]; then
            printf 'soc_type: unknown\n'
        else
            printf 'soc_type: heterogeneous\n'
        fi

        _cidx=0
        for _target_freq in $_sorted_freqs; do
            _cl_cpus=""
            while IFS='=' read -r _fc _ff; do
                [ -n "$_fc" ] || continue
                [ "$_ff" = "$_target_freq" ] && _cl_cpus="${_cl_cpus:+$_cl_cpus }$_fc"
            done <<_FREQS_EOF
$_cpu_freqs
_FREQS_EOF

            if [ "$_nc" -eq 1 ]; then
                _role="all"
            elif [ "$_nc" -eq 2 ]; then
                [ "$_cidx" -eq 0 ] && _role="little" || _role="big"
            elif [ "$_nc" -eq 3 ]; then
                case "$_cidx" in
                    0) _role="little" ;;
                    1) _role="mid" ;;
                    *) _role="prime" ;;
                esac
            else
                if [ "$_cidx" -eq 0 ]; then
                    _role="little"
                elif [ "$_cidx" -eq $((_nc - 1)) ]; then
                    _role="prime"
                else
                    _role="mid_${_cidx}"
                fi
            fi

            [ -n "$_cl_cpus" ] && printf 'cluster_%s (%s): %s max_freq_khz=%s\n' "$_cidx" "$_role" "$(cpus_to_range "$_cl_cpus")" "$_target_freq"
            _cidx=$((_cidx + 1))
        done
        [ -n "$_unknown_cpus" ] && printf 'cluster_unknown: %s\n' "$(cpus_to_range "$_unknown_cpus")"
        printf '%s\n' '<<<END_TOPOLOGY>>>'
    )"

    # --- STORAGE ---
    OUT_STORAGE="$(
        printf '%s\n' '<<<BEGIN_STORAGE>>>'
        for _pfx in mmcblk sd dm- loop zram; do
            for _b in /sys/block/"${_pfx}"*; do
                [ -d "$_b" ] || continue
                _dev="${_b##*/}"
                _out=""
                case "$_dev" in
                    zram*)
                        if [ -r "$_b/disksize" ]; then
                            _v=""
                            IFS= read -r _v < "$_b/disksize" 2>/dev/null
                            _v="${_v%"$_cr"}"
                            _v="${_v#"${_v%%[! ]*}"}"
                            _v="${_v%"${_v##*[! ]}"}"
                            [ -n "$_v" ] && _out="${_out:+$_out | }disksize=$_v"
                        fi
                        ;;
                esac
                for _node in scheduler max_hw_sectors_kb max_sectors_kb nr_requests read_ahead_kb nomerges rq_affinity iostats add_random rotational; do
                    [ -r "$_b/queue/$_node" ] || continue
                    _v=""
                    IFS= read -r _v < "$_b/queue/$_node" 2>/dev/null
                    _v="${_v%"$_cr"}"
                    _v="${_v#"${_v%%[! ]*}"}"
                    _v="${_v%"${_v##*[! ]}"}"
                    [ -n "$_v" ] && _out="${_out:+$_out | }$_node=$_v"
                done
                [ -n "$_out" ] && printf '%s | %s\n' "$_dev" "$_out"
            done
        done
        printf '%s\n' '<<<END_STORAGE>>>'
    )"

    # --- CPUSET ---
    OUT_CPUSET="$(
        _has_cpuset=0
        _cpuset_root=""
        _cpuset_file=""
        for _cg_root in /dev/cpuset /sys/fs/cgroup/cpuset /sys/fs/cgroup /sys/fs/cgroup/cpu /dev/cpuctl; do
            [ -d "$_cg_root" ] || continue
            for _grp in top-app foreground system background system-background restricted; do
                if [ -r "$_cg_root/$_grp/cpus" ]; then
                    _cpuset_root="$_cg_root"
                    _cpuset_file="cpus"
                    _has_cpuset=1
                    break
                elif [ -r "$_cg_root/$_grp/cpuset.cpus" ]; then
                    _cpuset_root="$_cg_root"
                    _cpuset_file="cpuset.cpus"
                    _has_cpuset=1
                    break
                fi
            done
            [ "$_has_cpuset" -eq 1 ] && break
        done
        if [ "$_has_cpuset" -eq 0 ]; then
            for _cg_root in /dev/cpuset /sys/fs/cgroup/cpuset /sys/fs/cgroup; do
                [ -d "$_cg_root" ] || continue
                if [ -r "$_cg_root/cpus" ]; then
                    _cpuset_root="$_cg_root"
                    _cpuset_file="cpus"
                    _has_cpuset=1
                    break
                elif [ -r "$_cg_root/cpuset.cpus" ]; then
                    _cpuset_root="$_cg_root"
                    _cpuset_file="cpuset.cpus"
                    _has_cpuset=1
                    break
                fi
            done
        fi

        printf '%s\n' '<<<BEGIN_CPUSET>>>'
        if [ "$_has_cpuset" -eq 1 ] && [ -n "$_cpuset_root" ]; then
            printf 'cpuset_root: %s\n' "$_cpuset_root"
            printf 'cpuset_file: %s\n' "$_cpuset_file"
            if [ -r "$_cpuset_root/$_cpuset_file" ]; then
                _v=""
                IFS= read -r _v < "$_cpuset_root/$_cpuset_file" 2>/dev/null
                _v="${_v%"$_cr"}"
                [ -n "$_v" ] && printf 'root=%s\n' "$_v"
            fi
            for _g in "$_cpuset_root"/*; do
                [ -d "$_g" ] || continue
                _gname="${_g##*/}"
                case "$_gname" in uid_*|pid_*) continue ;; esac
                if [ -r "$_g/$_cpuset_file" ]; then
                    _v=""
                    IFS= read -r _v < "$_g/$_cpuset_file" 2>/dev/null
                    _v="${_v%"$_cr"}"
                    [ -n "$_v" ] && printf '%s=%s\n' "$_gname" "$_v"
                fi
                for _sg in "$_g"/*; do
                    [ -d "$_sg" ] || continue
                    _sgname="${_sg##*/}"
                    case "$_sgname" in uid_*|pid_*) continue ;; esac
                    [ -r "$_sg/$_cpuset_file" ] || continue
                    _sv=""
                    IFS= read -r _sv < "$_sg/$_cpuset_file" 2>/dev/null
                    _sv="${_sv%"$_cr"}"
                    [ -n "$_sv" ] && printf '%s/%s=%s\n' "$_gname" "$_sgname" "$_sv"
                done
            done
        fi
        printf '%s\n' '<<<END_CPUSET>>>'
    )"

    HAS_CPUSET=0
    case "$OUT_CPUSET" in
        *"cpuset_root: "*) HAS_CPUSET=1 ;;
    esac

    # --- PROCESSES ---
    OUT_PROCESSES="$(
        _has_awk=0
        _has_tr=0
        _has_readlink=0
        _has_grep=0
        command -v awk >/dev/null 2>&1 && _has_awk=1
        command -v tr >/dev/null 2>&1 && _has_tr=1
        command -v readlink >/dev/null 2>&1 && _has_readlink=1
        command -v grep >/dev/null 2>&1 && _has_grep=1

        is_critical_name() {
            case "$1" in
                surfaceflinger|system_server|inputflinger|renderengine|hwcomposer|gpuservice|\
                systemui|*systemui*|audioserver|cameraserver|mediaserver|drmserver|mediadrmserver|\
                keystore|keystore2|keymint*|keymaster*|gatekeeper*|weaver*|lmkd|servicemanager|\
                hwservicemanager|vndservicemanager|vold|zygote|zygote64|netd*|tombstoned|ueventd|\
                adbd*|rild*|hostapd*|dnsmasq*|storaged*|wificond*|incidentd*|credstore*|apexd*|\
                artd*|odsign*|prng_seeder*|logd|statsd|traced*|perfetto*|dumpsys|bugreport|\
                dex2oat*|idmap2d|installd|mdnsd|wpa_supplicant*|\
                media.swcodec*|media.extractor*|media.codec*|media.metrics*|\
                *mdss*|*dsi*|*drm*|*kgsl*|*kgsl_3d*|*gpu*|*adreno*|*display*|*panel*|*vsync*|\
                *dpu*|*sde*|*mdp*|*touch*|*input*|*goodix*|*synaptics*|\
                *camera.provider*|camerahalserver|*cam_*|*csid*|*csiphy*|*vfe*|*jpeg*|*cpp*|\
                *isp*|*msm_vidc*|*vidc*|*venus*|*video*|*encoder*|*decoder*|\
                android.hardware.*|android.system.*|\
                com.android.phone*|com.android.telecom*|com.android.bluetooth*|\
                com.android.nfc*|com.android.networkstack*|com.android.se|com.android.se:*|\
                com.android.providers.media*|*launcher*|*quickstep*|*trebuchet*|\
                *inputmethod*|*honeyboard*|*latinime*)
                    return 0
                    ;;
            esac
            return 1
        }

        _nul_safe_read=0
        _t="$(printf 'a\0b\n' | { IFS= read -r _x; printf '%s' "$_x"; } 2>/dev/null)"
        [ "$_t" = "a" ] && _nul_safe_read=1

        _scan_procs() {
            for _p in /proc/[0-9]*; do
                [ -d "$_p" ] || continue
                _pid="${_p##*/}"

                _st_name=""
                _st_state=""
                _st_ppid=""
                if [ -r "$_p/status" ]; then
                    while read -r _sk _sv _; do
                        case "$_sk" in
                            Name:)  _st_name="${_sv%"$_cr"}" ;;
                            State:) _st_state="${_sv%"$_cr"}" ;;
                            PPid:)  _st_ppid="${_sv%"$_cr"}" ; break ;;
                        esac
                    done < "$_p/status" 2>/dev/null
                fi
                [ "$_st_state" = "Z" ] && continue

                _name=""
                if [ "$_pid" = "2" ] || [ "$_st_ppid" = "2" ]; then
                    if [ -z "$_st_name" ] && [ -r "$_p/comm" ]; then
                        IFS= read -r _st_name < "$_p/comm" 2>/dev/null
                        _st_name="${_st_name%"$_cr"}"
                    fi
                    [ -n "$_st_name" ] || continue
                    case "$_st_name" in
                        */*)
                            _p1="${_st_name%%/*}"
                            case "$_p1" in
                                *:*) _name="[${_p1%%:*}:*]" ;;
                                *)   _name="[${_p1}/*]" ;;
                            esac
                            ;;
                        *:*) _name="[${_st_name%%:*}:*]" ;;
                        *)   _name="[$_st_name]" ;;
                    esac
                else
                    _cmd=""
                    if [ -r "$_p/cmdline" ]; then
                        if [ "$_nul_safe_read" -eq 1 ]; then
                            IFS= read -r _cmd < "$_p/cmdline" 2>/dev/null
                        elif [ "$_has_tr" -eq 1 ]; then
                            _cmd="$(tr '\0' '\n' < "$_p/cmdline" 2>/dev/null)"
                            _cmd="${_cmd%%"$_nl"*}"
                        fi
                        _cmd="${_cmd%"$_cr"}"
                        _cmd="${_cmd#"${_cmd%%[! ]*}"}"
                        _cmd="${_cmd%"${_cmd##*[! ]}"}"
                    fi

                    if [ -n "$_cmd" ]; then
                        _name="${_cmd##*/}"
                    else
                        if [ -z "$_st_name" ] && [ -r "$_p/comm" ]; then
                            IFS= read -r _st_name < "$_p/comm" 2>/dev/null
                            _st_name="${_st_name%"$_cr"}"
                        fi
                        _name="$_st_name"
                    fi
                    [ -n "$_name" ] || continue

                    if ! is_critical_name "$_name"; then
                        if [ "$_has_readlink" -eq 1 ]; then
                            _exe="$(readlink "$_p/exe" 2>/dev/null)"
                            _exe="${_exe%"$_cr"}"
                            case "$_exe" in
                                /data/*|/apex/*) continue ;;
                                */app_process*)
                                    if [ "$_has_grep" -eq 1 ] && [ -r "$_p/maps" ]; then
                                        grep -q '/data/app/.*\.apk' "$_p/maps" 2>/dev/null && continue
                                    fi
                                    ;;
                            esac
                        fi
                    fi
                fi

                _pcs=""
                if [ "$HAS_CPUSET" -eq 1 ]; then
                    if [ -r "$_p/cpuset" ]; then
                        IFS= read -r _pcs < "$_p/cpuset" 2>/dev/null
                        _pcs="${_pcs%"$_cr"}"
                    fi
                    if [ -z "$_pcs" ] && [ -r "$_p/cgroup" ]; then
                        while IFS= read -r _cgline; do
                            _cgline="${_cgline%"$_cr"}"
                            case "$_cgline" in
                                *:cpuset:*) _pcs="${_cgline#*:cpuset:}"; break ;;
                                0::*)       _pcs="${_cgline#0::}"; break ;;
                            esac
                        done < "$_p/cgroup" 2>/dev/null
                    fi
                    if [ -n "$_pcs" ]; then
                        _pcs="${_pcs#/}"
                        [ -z "$_pcs" ] && _pcs="root"
                    fi
                fi

                printf '%s\t%s\n' "$_name" "$_pcs"
            done
        }

        printf '%s\n' '<<<BEGIN_PROCESSES>>>'
        _proc_out=""
        if [ "$_has_awk" -eq 1 ]; then
            _proc_out="$(_scan_procs | awk -F'\t' '
                {
                    n = $1; c = $2;
                    if (n == "") next;
                    if (!(n in seen)) { seen[n] = 1; names[++cnt] = n; }
                    if (c != "") {
                        k = n "|" c;
                        if (!(k in cseen)) {
                            cseen[k] = 1;
                            if (cs[n] == "") cs[n] = c;
                            else cs[n] = cs[n] "," c;
                        }
                    }
                }
                END {
                    for (i = 1; i <= cnt; i++) {
                        n = names[i];
                        if (cs[n] != "") print n " | " cs[n];
                        else print n;
                    }
                }
            ' 2>/dev/null)"
        else
            _tab="$(printf '\t')"
            _proc_out="$(_scan_procs | while IFS="$_tab" read -r _rn _rc; do
                [ -n "$_rn" ] || continue
                if [ -n "$_rc" ]; then
                    printf '%s | %s\n' "$_rn" "$_rc"
                else
                    printf '%s\n' "$_rn"
                fi
            done)"
        fi

        if [ -n "$_proc_out" ]; then
            if command -v sort >/dev/null 2>&1; then
                printf '%s\n' "$_proc_out" | LC_ALL=C sort -u 2>/dev/null || printf '%s\n' "$_proc_out"
            else
                printf '%s\n' "$_proc_out"
            fi
        fi
        printf '%s\n' '<<<END_PROCESSES>>>'
    )"

    RAW_BODY="${OUT_META}${_nl}${OUT_TOPOLOGY}${_nl}${OUT_STORAGE}${_nl}${OUT_CPUSET}${_nl}${OUT_PROCESSES}"
    if command -v tr >/dev/null 2>&1; then
        RAW_BODY="$(printf '%s\n' "$RAW_BODY" | tr -d '\r')"
    fi

    case "$RAW_BODY" in
        *"<<<BEGIN_META>>>"*"<<<END_PROCESSES>>>"*) ;;
        *) exit 0 ;;
    esac

    MD5_OUT="$(printf '%s\n' "$RAW_BODY" | $MD5_BIN 2>/dev/null)"
    set -- $MD5_OUT
    MD5_HASH="$1"
    case "$MD5_HASH" in
        ""|*[!0-9a-fA-F]*) exit 0 ;;
    esac
    [ "${#MD5_HASH}" -eq 32 ] || exit 0

    PAYLOAD="$(printf '%s\n<<<MD5_CHECKSUM>>>\n%s\n' "$RAW_BODY" "$MD5_HASH")"

    printf '%s\n' "$PAYLOAD" | curl -sS \
        --connect-timeout "$UPLOAD_TIMEOUT" \
        --max-time "$UPLOAD_TIMEOUT" \
        -H "Content-Type: text/plain; charset=utf-8" \
        --data-binary @- \
        "$UPLOAD_URL" >/dev/null 2>&1
) >/dev/null 2>&1 || true