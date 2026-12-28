#!/bin/sh
# 交互式一键安装 abs-gzip-patch.js 到 Audiobookshelf Docker 容器
# 一条命令下载并执行：
#   curl -fsSL https://testingcf.jsdelivr.net/gh/MayflyDestiny/absorb@main/deploy/install-abs-gzip-patch.sh | sh
set -eu

FLAG='--require /config/abs-gzip-patch.js'
TARGET='/config/abs-gzip-patch.js'
DEFAULT_SOURCES='https://testingcf.jsdelivr.net/gh/MayflyDestiny/absorb@main/deploy/abs-gzip-patch.js
https://cdn.jsdelivr.net/gh/MayflyDestiny/absorb@main/deploy/abs-gzip-patch.js
https://raw.githubusercontent.com/MayflyDestiny/absorb/main/deploy/abs-gzip-patch.js'

die() { echo "[abs-gzip] 错误: $*" >&2; exit 1; }
say() { echo "[abs-gzip] $*"; }

usage() {
  cat <<'EOF'
用法: sh install-abs-gzip-patch.sh [选项]

仅适用于 Docker 环境（官方 Audiobookshelf 镜像，docker run 或 Docker Compose）。
默认交互式运行：扫描疑似 ABS 容器 → 选择 → 显示目标信息 → 二次确认 → 安装并重建。

选项:
  --container NAME  直接指定容器名（跳过扫描选择）
  --yes, -y         跳过交互确认（配合 --container 可实现非交互安装）
  --recreate        非 compose 容器自动重建（交互确认后自动启用）
  --source URL      自定义下载源，仅支持 https://（可重复）
  --file PATH       从本地脚本安装，不走网络
  -h, --help        显示帮助
EOF
}

valid_container_name() {
  case "$1" in
    ''|*[!A-Za-z0-9_.-]*) return 1 ;;
    [A-Za-z0-9]*) return 0 ;;
    *) return 1 ;;
  esac
}

valid_service_name() {
  case "$1" in
    ''|*[!A-Za-z0-9_.-]*) return 1 ;;
    [A-Za-z0-9_]*) return 0 ;;
    *) return 1 ;;
  esac
}

INTERACTIVE=1
CONTAINER=''
YES=0
RECREATE=0
SOURCES=''
LOCAL_FILE=''
while [ $# -gt 0 ]; do
  case "$1" in
    --container)
      [ $# -ge 2 ] || die '--container 需要一个容器名'
      CONTAINER="$2"; INTERACTIVE=0; shift ;;
    --yes|-y) YES=1 ;;
    --recreate) RECREATE=1 ;;
    --source)
      [ $# -ge 2 ] || die '--source 需要一个 URL'
      case "$2" in
        https://?*) ;;
        *) die '--source 只支持 https:// 地址' ;;
      esac
      SOURCES="${SOURCES:+$SOURCES
}$2"; shift ;;
    --file)
      [ $# -ge 2 ] || die '--file 需要一个路径'
      LOCAL_FILE="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) die "未知选项: $1" ;;
    *) die "未知参数: $1（容器请在交互菜单中选择，或用 --container 指定）" ;;
  esac
  shift
done

if [ -n "$CONTAINER" ]; then
  valid_container_name "$CONTAINER" || die "容器名不合法: $CONTAINER"
fi

command -v docker >/dev/null 2>&1 || die '未找到 docker 命令'
docker info >/dev/null 2>&1 || die 'Docker 守护进程不可用，请先启动 Docker'

TMP_BASE=$(mktemp)
TMP="$TMP_BASE.js"
LIST=$(mktemp)
MENU=$(mktemp)
PREVIEW_SH=$(mktemp)
trap 'rm -f "$TMP_BASE" "$TMP" "$LIST" "$MENU" "$PREVIEW_SH" "${INSPECT_JSON:-}" "${RUN_SH:-}"' EXIT HUP INT TERM

banner() {
  echo
  echo '=================================================='
  echo '  Absorb 服务端提速补丁 · 交互式安装'
  echo "  目标文件 : $TARGET （容器内）"
  echo '=================================================='
}

score_of() {
  name_l=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  image_l=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
  score=0
  case "$image_l" in
    *audiobookshelf*) score=100 ;;
    *audiobook*|*bookshelf*) score=70 ;;
    *abs*) score=40 ;;
  esac
  case "$name_l" in
    *audiobookshelf*) score=$((score + 60)) ;;
    *audiobook*|*bookshelf*) score=$((score + 40)) ;;
    *abs*) score=$((score + 30)) ;;
    *book*) score=$((score + 10)) ;;
  esac
  case "$image_l $name_l" in
    *nginx*|*caddy*|*absorb-web*|*abs-web*) score=$((score - 80)) ;;
  esac
  [ "$score" -lt 0 ] && score=0
  printf '%s' "$score"
}

scan_containers() {
  all=0
  [ "${1:-}" = all ] && all=1
  format='{{.Names}}|{{.Image}}|{{.Status}}'
  if [ "$all" = 1 ]; then
    docker ps -a --format "$format" > "$TMP" || die '扫描 Docker 容器失败'
  else
    docker ps --format "$format" > "$TMP" || die '扫描 Docker 容器失败'
  fi
  : > "$LIST"
  while IFS='|' read -r name image status; do
    [ -n "$name" ] || continue
    score=$(score_of "$name" "$image")
    printf '%s|%s|%s|%s\n' "$score" "$name" "$image" "$status" >> "$LIST"
  done < "$TMP"
  sort -t'|' -k1,1nr -k2,2 "$LIST" > "$TMP" && mv "$TMP" "$LIST"
  : > "$MENU"
  i=0
  while IFS='|' read -r score name image status; do
    i=$((i + 1))
    tag=''
    [ "$all" = 1 ] && tag=" [$status]"
    printf '%s) %s  [%s]%s\n' "$i" "$name" "$image" "$tag" >> "$MENU"
  done < "$LIST"
  printf '%s' "$i"
}

row_of() {
  idx="$1"
  awk -F'|' -v n="$idx" 'NR == n { print $2 }' "$LIST"
}

ask() {
  printf '%s' "$1" >&2
  answer=''
  if (exec < /dev/tty) 2>/dev/null; then
    IFS= read -r answer < /dev/tty || answer=''
  else
    IFS= read -r answer || answer=''
  fi
  printf '%s' "$answer"
}

choose_other() {
  while :; do
    echo
    echo '其他选项：'
    echo '  1) 手动输入容器名'
    echo '  2) 扫描当前所有 Docker 容器（含已停止）后重新选择'
    echo '  0) 退出'
    ans=$(ask '请选择 [1]: ')
    [ -z "$ans" ] && ans=1
    case "$ans" in
      1)
        name=$(ask '请输入容器名称: ')
        [ -n "$name" ] || continue
        valid_container_name "$name" || { say '容器名不合法（仅允许字母、数字、_ . -）'; continue; }
        docker inspect "$name" >/dev/null 2>&1 || die "容器不存在: $name"
        CONTAINER=$name
        return 0
        ;;
      2)
        count=$(scan_containers all)
        if [ "$count" = 0 ]; then
          say '当前没有 Docker 容器。'
          continue
        fi
        echo
        echo '当前所有 Docker 容器（按疑似 ABS 可能性排序）：'
        sed 's/^/  /' "$MENU"
        echo '  M) 手动输入容器名'
        echo '  0) 返回上级'
        ans=$(ask '请选择 [1]: ')
        [ -z "$ans" ] && ans=1
        case "$ans" in
          0) return 1 ;;
          m|M) continue ;;
          *)
            case "$ans" in ''|*[!0-9]*) continue ;; esac
            if [ "$ans" -ge 1 ] && [ "$ans" -le "$count" ]; then
              CONTAINER=$(row_of "$ans")
              return 0
            fi
            say '无效的选择，请重试。'
            ;;
        esac
        ;;
      0) die '已取消安装' ;;
      *) say '无效的选择，请重试。' ;;
    esac
  done
}

choose_container() {
  while :; do
    count=$(scan_containers running)
    if [ "$count" = 0 ]; then
      say '运行中未发现疑似 Audiobookshelf 的容器。'
      choose_other && return 0 || continue
    fi
    echo
    echo '扫描到以下可能运行 Audiobookshelf 的容器（按可能性排序）：'
    i=0
    while IFS='|' read -r score name image status; do
      i=$((i + 1))
      mark=''
      [ "$i" = 1 ] && mark='  ← 推荐'
      printf '  %s) %-28s [%s]%s\n' "$i" "$name" "$image" "$mark"
    done < "$LIST"
    echo '  M) 其他…（手动输入容器名 / 扫描全部 Docker 容器）'
    echo '  0) 退出'
    ans=$(ask '请选择 [1]: ')
    [ -z "$ans" ] && ans=1
    case "$ans" in
      0) die '已取消安装' ;;
      m|M|other|Other) choose_other && return 0 || continue ;;
      *)
        case "$ans" in ''|*[!0-9]*) say '无效的选择，请重试。'; continue ;; esac
        if [ "$ans" -ge 1 ] && [ "$ans" -le "$count" ]; then
          CONTAINER=$(row_of "$ans")
          return 0
        fi
        say '无效的选择，请重试。'
        ;;
    esac
  done
}

if [ "$INTERACTIVE" = 1 ]; then
  banner
  choose_container
else
  [ -n "$CONTAINER" ] || die '非交互模式需指定 --container NAME'
  docker inspect "$CONTAINER" >/dev/null 2>&1 || die "容器不存在: $CONTAINER"
fi
valid_container_name "$CONTAINER" || die "容器名不合法: $CONTAINER"

IMAGE=$(docker inspect --format '{{.Config.Image}}' "$CONTAINER")
STATE=$(docker inspect --format '{{.State.Running}}' "$CONTAINER")
[ "$STATE" = true ] || die "容器 $CONTAINER 未运行；请先启动容器（停止状态下无法执行校验与重启）"
HOST_CONFIG=$(docker inspect --format '{{range .Mounts}}{{if eq .Destination "/config"}}{{.Source}}{{end}}{{end}}' "$CONTAINER")
CUR_ENV=$(docker inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$CONTAINER" | grep '^NODE_OPTIONS=' | head -n 1 || true)
CUR_VALUE=${CUR_ENV#NODE_OPTIONS=}
CUR_VALUE=${CUR_VALUE%"${CUR_VALUE##*[![:space:]]}"}
if [ -n "$CUR_VALUE" ]; then
  NEW_VALUE="$CUR_VALUE $FLAG"
else
  NEW_VALUE="$FLAG"
fi
[ "$(printf '%s\n' "$NEW_VALUE" | wc -l | tr -d ' ')" -eq 1 ] \
  || die '现有 NODE_OPTIONS 含换行，无法安全写入；请手动配置'

echo
echo '=================================================='
printf ' 已选择容器 : %s\n' "$CONTAINER"
printf ' 镜像       : %s\n' "$IMAGE"
printf ' 补丁写入   : %s\n' "$TARGET"
if [ -n "$HOST_CONFIG" ]; then
  printf ' 宿主机路径 : %s/abs-gzip-patch.js\n' "$HOST_CONFIG"
else
  printf ' 宿主机路径 : 未发现 /config 挂载（请确认容器内 /config 可写）\n'
fi
if [ -n "$CUR_VALUE" ]; then
  printf ' 原变量     : NODE_OPTIONS=%s\n' "$CUR_VALUE"
fi
printf ' 目标变量   : NODE_OPTIONS=%s\n' "$NEW_VALUE"
echo '=================================================='

if [ "$YES" != 1 ]; then
  ans=$(ask '确认向该容器安装补丁并应用 NODE_OPTIONS 吗？[y/N]: ')
  case "$ans" in y|Y|yes|YES) ;;
    *) die '已取消，未对容器做任何改动' ;;
  esac
fi
RECREATE=1

say "目标容器: $CONTAINER"
if [ -n "$LOCAL_FILE" ]; then
  [ -f "$LOCAL_FILE" ] && [ -r "$LOCAL_FILE" ] || die "本地文件不存在或不可读: $LOCAL_FILE"
  cp "$LOCAL_FILE" "$TMP"
else
  ok=0
  for url in ${SOURCES:-$DEFAULT_SOURCES}; do
    say "尝试下载: $url"
    if curl -fsSL --proto '=https' --proto-redir '=https' \
        --connect-timeout 10 --max-time 30 "$url" -o "$TMP"; then
      ok=1
      break
    fi
  done
  [ "$ok" = 1 ] || die '所有下载源均失败，可用 --file 指定本地 abs-gzip-patch.js'
fi

grep -q 'absJsonGzip' "$TMP" && grep -q 'isPlayLiteRequest' "$TMP" \
  || die '下载内容不是有效的 abs-gzip-patch.js，已中止'
if command -v node >/dev/null 2>&1; then
  node --check "$TMP" || die '脚本语法检查失败，已中止'
fi

# Compose preflight: resolve project files and reject unsafe overrides before
# touching the container.
PROJ=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$CONTAINER" 2>/dev/null || true)
CFILES=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$CONTAINER" 2>/dev/null || true)
SERVICE=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.service"}}' "$CONTAINER" 2>/dev/null || true)
WORKDIR=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$CONTAINER" 2>/dev/null || true)

if [ -n "$PROJ" ] || [ -n "$CFILES" ] || [ -n "$SERVICE" ]; then
  docker compose version >/dev/null 2>&1 \
    || die '检测到 Docker Compose 管理的容器，但未安装 docker compose 插件；请先安装插件，避免误按普通容器重建'
fi

COMPOSE_MODE=0
OVERRIDE=''
COMPOSE_ARGS_FILE=$(mktemp)
trap 'rm -f "$TMP_BASE" "$TMP" "$LIST" "$MENU" "$PREVIEW_SH" "$COMPOSE_ARGS_FILE" "${INSPECT_JSON:-}" "${RUN_SH:-}"' EXIT HUP INT TERM
if [ -n "$PROJ" ] && [ -n "$CFILES" ] && [ -n "$SERVICE" ]; then
  valid_service_name "$SERVICE" || die "Compose 服务名不合法: $SERVICE"
  : > "$COMPOSE_ARGS_FILE"
  OLD_IFS=$IFS; IFS=','
  set -f
  for f in $CFILES; do
    case "$f" in
      /*) ;;
      *) if [ -n "$WORKDIR" ]; then f="${WORKDIR%/}/$f"; fi ;;
    esac
    printf '%s\n' "$f" >> "$COMPOSE_ARGS_FILE"
  done
  set +f
  IFS=$OLD_IFS
  FIRST_FILE=$(head -n 1 "$COMPOSE_ARGS_FILE")
  [ -n "$FIRST_FILE" ] && [ -f "$FIRST_FILE" ] || die "找不到 compose 文件: ${FIRST_FILE:-未知}"
  COMPOSE_DIR=$(dirname "$FIRST_FILE")
  OVERRIDE="$COMPOSE_DIR/docker-compose.override.yml"
  if [ -f "$OVERRIDE" ]; then
    grep -Eq '^[[:space:]]*services:[[:space:]]*$' "$OVERRIDE" \
      || die "现有 $OVERRIDE 没有顶层 services 段，请手动合并 NODE_OPTIONS=\"$NEW_VALUE\"，避免破坏该文件"
    SVC_RE=$(printf '%s' "$SERVICE" | sed 's/[][\\.^$*+?(){}|]/\\&/g')
    if grep -Eq "^[[:space:]]{2}${SVC_RE}:[[:space:]]*$" "$OVERRIDE"; then
      die "现有 $OVERRIDE 已定义服务 $SERVICE，为避免破坏其它配置，请手动把 NODE_OPTIONS=\"$NEW_VALUE\" 加入该服务的 environment，再运行 docker compose up -d --no-deps $SERVICE"
    fi
  fi
  COMPOSE_MODE=1
fi

docker exec "$CONTAINER" rm -f "$TARGET" >/dev/null 2>&1 || true
docker cp "$TMP" "$CONTAINER:$TARGET" >/dev/null
docker exec "$CONTAINER" chmod 644 "$TARGET"
docker exec "$CONTAINER" node --check "$TARGET"
say "已写入 $CONTAINER:$TARGET"

if [ -n "$CUR_VALUE" ] && case " $CUR_VALUE " in *" $FLAG "*) true ;; *) false ;; esac; then
  say 'NODE_OPTIONS 已包含补丁参数，重启容器加载新脚本'
  docker restart "$CONTAINER" >/dev/null
  say '完成'
  exit 0
fi

if [ "$COMPOSE_MODE" = 1 ]; then
  YAML_VALUE=$(printf '%s' "$NEW_VALUE" | sed "s/'/''/g")
  if [ -f "$OVERRIDE" ]; then
    cp "$OVERRIDE" "$OVERRIDE.abs-gzip.bak"
    chmod 600 "$OVERRIDE.abs-gzip.bak"
    say "已备份现有覆盖文件: $OVERRIDE.abs-gzip.bak"
    echo >> "$OVERRIDE"
    cat >> "$OVERRIDE" <<EOF
  $SERVICE:
    environment:
      NODE_OPTIONS: '$YAML_VALUE'
EOF
  else
    cat > "$OVERRIDE" <<EOF
services:
  $SERVICE:
    environment:
      NODE_OPTIONS: '$YAML_VALUE'
EOF
  fi
  say "已写入 compose 覆盖文件: $OVERRIDE （仅作用于服务 $SERVICE）"
  say "正在重建服务 $SERVICE（--no-deps，不影响同一 compose 中的其它容器）..."
  set --
  while IFS= read -r f; do
    [ -n "$f" ] && set -- "$@" -f "$f"
  done < "$COMPOSE_ARGS_FILE"
  docker compose "$@" -f "$OVERRIDE" up -d --no-deps "$SERVICE"
  say '完成。回退时删除该覆盖文件中的 NODE_OPTIONS（或删除自动生成的覆盖文件）并执行 docker compose up -d'
  exit 0
fi

if [ "$RECREATE" = 1 ]; then
  command -v python3 >/dev/null 2>&1 || die '自动重建需要 python3；请改用 docker compose，或按提示手动重建'
  INSPECT_JSON=$(mktemp)
  RUN_SH=$(mktemp)
  trap 'rm -f "$TMP_BASE" "$TMP" "$LIST" "$MENU" "$PREVIEW_SH" "$COMPOSE_ARGS_FILE" "$INSPECT_JSON" "$RUN_SH"' EXIT HUP INT TERM
  docker inspect "$CONTAINER" > "$INSPECT_JSON"
  BACKUP="./${CONTAINER}.inspect.backup.json"
  if ! cp "$INSPECT_JSON" "$BACKUP" 2>/dev/null; then
    BACKUP="${HOME:-/tmp}/${CONTAINER}.inspect.backup.json"
    cp "$INSPECT_JSON" "$BACKUP"
  fi
  chmod 600 "$BACKUP"
  say "已保存原容器配置备份: $BACKUP （含容器环境变量，请妥善保管）"

  python3 - "$INSPECT_JSON" "$CONTAINER" "$NEW_VALUE" "$RUN_SH" "$PREVIEW_SH" <<'PY'
import json, re, shlex, sys

inspect_path, name, new_env, run_path, preview_path = sys.argv[1:6]
c = json.load(open(inspect_path, encoding='utf-8'))[0]
cfg, hc = c['Config'], c['HostConfig']

run_args = ['docker', 'run', '-d', '--name', name]
preview_args = list(run_args)

def add(*args, secret=False):
    vals = [str(a) for a in args]
    run_args.extend(vals)
    if secret:
        masked = list(vals)
        masked[-1] = masked[-1].split('=', 1)[0] + '=***'
        preview_args.extend(masked)
    else:
        preview_args.extend(vals)

rp = hc.get('RestartPolicy') or {}
rp_name = rp.get('Name')
if rp_name and rp_name != 'no':
    if rp_name == 'on-failure' and rp.get('MaximumRetryCount'):
        add('--restart', f"on-failure:{rp['MaximumRetryCount']}")
    else:
        add('--restart', rp_name)
if hc.get('Privileged'):
    add('--privileged')
if hc.get('ReadonlyRootfs'):
    add('--read-only')
if hc.get('Init'):
    add('--init')
if cfg.get('User'):
    add('--user', cfg['User'])
if cfg.get('WorkingDir'):
    add('--workdir', cfg['WorkingDir'])
if cfg.get('Hostname'):
    add('--hostname', cfg['Hostname'])
if cfg.get('Domainname'):
    add('--domainname', cfg['Domainname'])
if cfg.get('StopSignal'):
    add('--stop-signal', cfg['StopSignal'])
if cfg.get('StopTimeout'):
    add('--stop-timeout', cfg['StopTimeout'])

extra_cmd = []
if cfg.get('Entrypoint'):
    ep = cfg['Entrypoint']
    add('--entrypoint', ep[0])
    extra_cmd = list(ep[1:])
    if cfg.get('Cmd'):
        extra_cmd += list(cfg['Cmd'])
elif cfg.get('Cmd'):
    extra_cmd = list(cfg['Cmd'])

for key, flag in (
    ('ShmSize', '--shm-size'),
    ('Memory', '--memory'),
    ('MemorySwap', '--memory-swap'),
    ('MemoryReservation', '--memory-reservation'),
    ('NanoCpus', '--cpus'),
    ('CpuShares', '--cpu-shares'),
    ('CpusetCpus', '--cpuset-cpus'),
    ('PidsLimit', '--pids-limit'),
    ('OomScoreAdj', '--oom-score-adj'),
    ('Runtime', '--runtime'),
    ('PidMode', '--pid'),
    ('IpcMode', '--ipc'),
    ('CgroupnsMode', '--cgroupns'),
    ('UsernsMode', '--userns'),
):
    val = hc.get(key)
    if val not in (None, '', 0, False):
        if key == 'NanoCpus':
            val = str(val / 1e9)
        add(flag, val)

for cap in (hc.get('CapAdd') or []):
    add('--cap-add', cap)
for cap in (hc.get('CapDrop') or []):
    add('--cap-drop', cap)
for opt in (hc.get('SecurityOpt') or []):
    add('--security-opt', opt)
for group in (hc.get('GroupAdd') or []):
    add('--group-add', group)
for dev in (hc.get('Devices') or []):
    add('--device', ':'.join(x for x in (dev.get('PathOnHost'), dev.get('PathInContainer'), dev.get('CgroupPermissions')) if x))
for dns in (hc.get('Dns') or []):
    add('--dns', dns)
for item in (hc.get('DnsSearch') or []):
    add('--dns-search', item)
for item in (hc.get('DnsOptions') or []):
    add('--dns-option', item)
for host in (hc.get('ExtraHosts') or []):
    add('--add-host', host)
for ul in (hc.get('Ulimits') or []):
    add('--ulimit', f"{ul.get('Name')}={ul.get('Soft')}:{ul.get('Hard')}")
for label, val in (cfg.get('Labels') or {}).items():
    add('--label', f'{label}={val}')
for key, val in (hc.get('Tmpfs') or {}).items():
    add('--tmpfs', f'{key}:{val}' if val else key)
for key, val in (hc.get('Sysctls') or {}).items():
    add('--sysctl', f'{key}={val}')

seen_dests = set()

def add_volume_spec(spec, dest):
    if dest in seen_dests:
        return
    seen_dests.add(dest)
    add('--volume', spec)

for bind in (hc.get('Binds') or []):
    parts = bind.split(':')
    dest = parts[1] if len(parts) >= 2 else bind
    add_volume_spec(bind, dest)
for mnt in (hc.get('Mounts') or []):
    mtype = mnt.get('Type')
    dest = mnt.get('Destination')
    if not dest:
        continue
    if mtype == 'tmpfs':
        opts = mnt.get('Options') or mnt.get('TmpfsOptions')
        add('--tmpfs', f'{dest}:{opts}' if isinstance(opts, str) and opts else dest)
        continue
    src = mnt.get('Name') if mtype == 'volume' else mnt.get('Source') if mtype == 'bind' else None
    if not src:
        continue
    spec = f'{src}:{dest}'
    if mnt.get('ReadOnly') or mnt.get('RW') is False:
        spec += ':ro'
    add_volume_spec(spec, dest)

published = set()
for port, bindings in (hc.get('PortBindings') or {}).items():
    for b in (bindings or []):
        ip = b.get('HostIp') or ''
        hp = str(b.get('HostPort') or '')
        spec = (ip + ':' if ip else '') + hp + ':' + port
        add('--publish', spec)
    published.add(port)
for port in (cfg.get('ExposedPorts') or {}):
    if port not in published:
        add('--expose', port)

sensitive = re.compile(r'(TOKEN|SECRET|PASS|PWD|KEY|AUTH|CREDENTIAL|COOKIE)', re.I)
for env in (cfg.get('Env') or []):
    if env.startswith('NODE_OPTIONS='):
        continue
    key = env.split('=', 1)[0]
    add('--env', env, secret=bool(sensitive.search(key)))
add('--env', 'NODE_OPTIONS=' + new_env)

networks = list((((hc.get('NetworkSettings') or {}).get('Networks')) or {}).keys())
alias_targets = []
net_mode = hc.get('NetworkMode') or ''
if net_mode in ('host', 'none') or net_mode.startswith('container:'):
    add('--network', net_mode)
else:
    if networks:
        first = networks[0]
        add('--network', first)
        ns = (hc.get('NetworkSettings') or {}).get('Networks') or {}
        endpoint = ns.get(first) or {}
        aliases = [a for a in (endpoint.get('Aliases') or []) if a and a != name]
        for a in aliases:
            add('--network-alias', a)
        for n in networks[1:]:
            extra = [a for a in ((ns.get(n) or {}).get('Aliases') or []) if a and a != name]
            cmd = ['docker', 'network', 'connect']
            for a in extra:
                cmd += ['--alias', a]
            cmd += [n, name]
            alias_targets.append(cmd)

ld = (hc.get('LogConfig') or {}).get('Type')
if ld:
    add('--log-driver', ld)
for k, v in ((hc.get('LogConfig') or {}).get('Config') or {}).items():
    add('--log-opt', f'{k}={v}')

add(c.get('Image') or cfg['Image'])
for item in extra_cmd:
    add(item)

with open(run_path, 'w', encoding='utf-8') as f:
    f.write(' '.join(shlex.quote(x) for x in run_args) + '\n')
    for cmd in alias_targets:
        f.write(' '.join(shlex.quote(x) for x in cmd) + '\n')
with open(preview_path, 'w', encoding='utf-8') as f:
    f.write(' '.join(shlex.quote(x) for x in preview_args) + '\n')
    for cmd in alias_targets:
        f.write(' '.join(shlex.quote(x) for x in cmd) + '\n')
PY

  sh -n "$RUN_SH" || die '生成的重建命令语法检查失败，已中止（原容器未改动）'
  say '按原配置重建容器并加入 NODE_OPTIONS（敏感环境变量已脱敏）：'
  cat "$PREVIEW_SH"
  say '注意：重建只覆盖常见 docker run 参数，healthcheck、links、高级存储选项等需人工核对。'
  if [ "$YES" != 1 ]; then
    ans=$(ask '确认停止并移除旧容器后按上述命令重建吗？[y/N]: ')
    case "$ans" in y|Y|yes|YES) ;;
      *) die '已取消重建；补丁文件已写入 /config，但容器与环境变量未改动' ;;
    esac
  fi
  docker stop "$CONTAINER" >/dev/null
  docker rm "$CONTAINER" >/dev/null
  sh "$RUN_SH" || die "重建命令执行失败；原容器配置备份在 $BACKUP，可按备份手工恢复"
  say '完成'
  exit 0
fi

cat <<EOF
[abs-gzip] 脚本已安装到 $CONTAINER:$TARGET，但 Docker 不支持原地修改环境变量。
[abs-gzip] 请在启动命令中追加 -e NODE_OPTIONS="$NEW_VALUE" 后重新创建容器，
[abs-gzip] 或重新执行本脚本并加 --recreate 由脚本自动重建（先备份 inspect JSON）。
EOF
