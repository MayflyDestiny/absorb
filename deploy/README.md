<div align="center">

# 🧩 Absorb 部署资源

**Audiobookshelf 提速补丁 · 交互式安装脚本 · Absorb Web Nginx 模板**

[快速选择](#-快速选择) · [使用方法](#-使用方法) · [模块说明](#-模块说明) · [组合建议](#-组合建议) · [故障排查](#-故障排查)

</div>

---

本目录存放 Absorb 部署相关的辅助资源：可选为 Audiobookshelf（ABS）服务端启用 API JSON gzip 与 `/play` 轻量响应、提供交互式一键安装脚本，以及 Absorb Web Docker 镜像的 Nginx 配置模板。各文件可独立使用。

> [!IMPORTANT]
> `NODE_OPTIONS=--require` 只加载容器内的本地文件，远端地址仅用于下载；新增环境变量后必须重建容器，`docker restart` 不会生效。

## 📁 目录说明

| 文件 | 用途 |
| --- | --- |
| [`abs-gzip-patch.js`](./abs-gzip-patch.js) | ABS 服务端运行期补丁：API JSON gzip 与 `/play` Play Lite |
| [`install-abs-gzip-patch.sh`](./install-abs-gzip-patch.sh) | 交互式安装脚本：自动发现 ABS 容器、写入补丁、配置环境变量并重建生效 |
| [`nginx/`](./nginx/) | Absorb Web Docker 镜像的 Nginx 配置模板（`18-absorb-server.envsh`、`default.conf.template`） |

## 🚀 快速选择

| 需求 | 文件 | 影响范围 | 是否需要参数 |
| --- | --- | --- | :---: |
| 给 ABS 服务端启用 API 压缩与起播减包 | [`abs-gzip-patch.js`](./abs-gzip-patch.js) | `/api/*` JSON 与带标记的 `/play` | 否 |
| 不想手动复制文件与重建容器 | [`install-abs-gzip-patch.sh`](./install-abs-gzip-patch.sh) | 选定的 ABS 容器及其 compose 配置 | 否 |
| 自行构建 Absorb Web 镜像 | [`nginx/`](./nginx/) | `Dockerfile.web` 生成的 Nginx 容器 | `SERVER_URL`、`ABSORB_AT_ROOT` |

### 按需求选择

- 只想让 Absorb 起播更快：执行一行命令运行交互脚本，它会自动下载并部署 `abs-gzip-patch.js`。
- 想逐步自己控制：按下方「模块说明」手动操作。
- 只关心 Absorb Web 镜像：查看 [`nginx/`](./nginx/)，与服务端补丁无关。

## ⚙️ 使用方法

> [!NOTE]
> 补丁与安装脚本**仅适用于官方 Docker 版 Audiobookshelf**（Node/Express 架构、`/config` 可写）。裸机或其他非 Docker 部署不在适配范围内，需要自行放置脚本并以 `NODE_OPTIONS=--require <路径>` 启动对应 Node 进程。

### 一键脚本

1. 确认 ABS 官方 Docker 容器正在运行，且 `/config` 持久化目录可写。
2. 下载并执行交互式安装脚本：

   ```bash
   curl -fsSL https://testingcf.jsdelivr.net/gh/MayflyDestiny/absorb@main/deploy/install-abs-gzip-patch.sh | sh
   ```

3. 在菜单中选择容器：按疑似 ABS 可能性排序，回车默认第一项；也可输入 `M` 手动填写容器名，或扫描当前所有 Docker 容器后重新选择。
4. 核对显示的容器名称、`/config/abs-gzip-patch.js`、原 `NODE_OPTIONS` 与目标变量并确认，脚本随即写入补丁并重建容器。
5. 按下方「最终验收」确认压缩与播放正常。

> [!TIP]
> jsDelivr CDN 与 GitHub Raw 指向同一文件，选连通性更好的一个即可；建议先下载脚本检查内容再执行。

### 手动添加

1. 从远端把脚本写入容器 `/config/abs-gzip-patch.js`：

   ```bash
   curl -fsSL https://testingcf.jsdelivr.net/gh/MayflyDestiny/absorb@main/deploy/abs-gzip-patch.js \
     | docker exec -i <abs容器名> sh -c 'cat > /config/abs-gzip-patch.js'
   ```

2. 在容器环境变量中追加 `NODE_OPTIONS=--require /config/abs-gzip-patch.js`（已有 `NODE_OPTIONS` 时以空格追加、保留原值，不要覆盖）：

   ```yaml
   # docker-compose.yml
   environment:
     - NODE_OPTIONS=--require /config/abs-gzip-patch.js
   ```

   ```bash
   # docker run
   -e NODE_OPTIONS="--require /config/abs-gzip-patch.js"
   ```

3. 重建容器使环境变量生效（Compose 用 `docker compose up -d --no-deps <service>`，普通容器按原参数重新 `docker run`），再按下方「最终验收」确认。

> [!NOTE]
> `docker restart` 不会让新增的环境变量生效，必须重建容器。

## 📦 模块说明

### 🚀 abs-gzip-patch.js

> [!NOTE]
> 仅适用于 Docker 版 Audiobookshelf（官方镜像，Node/Express）。请通过容器内路径 `/config/abs-gzip-patch.js` 加载；非 Docker 安装需自行适配，不保证可用。

纯 Node.js 运行期补丁（仅依赖内置 `zlib`、`module`），通过 `NODE_OPTIONS=--require /config/abs-gzip-patch.js` 加载，拦截 `require('express')` 注册中间件，不重建镜像、不改 ABS 源码。

| 能力 | 行为 |
| --- | --- |
| API JSON gzip | 仅 `/api/*` 中 `application/json` 且 ≥ 1 KB；< 64 KB 用 `gzipSync` 保留 `Content-Length`（同步压缩失败时先回退异步完整 gzip，再失败回退明文），≥ 64 KB 用 `createGzip` 流式切片 + 背压；若实际响应超出声明的长度会自动转流式。音频 Range、封面、EPUB/PDF、HTML 不受影响 |
| Play Lite | `POST /api/items/:id/play[/:episodeId]?absorbPlayLite=1` 且 200、含 `libraryItem` 与 `audioTracks` 时，序列化前删除 `libraryItem` 并设 `x-absorb-play-lite: 1` |

实测参考：`GET item` 2.79 MB → 278 KB；`POST /play` 7.25 MB → 239 KB 传输 / 2.31 MB 解码；点击 → 播放约 3.24 s → 1.96 s；音频 Range 仍为 `206` 且无压缩。

### 🛠️ install-abs-gzip-patch.sh

> [!NOTE]
> 仅适用于 **Docker 环境**（`docker run` 或 Docker Compose 管理的官方 ABS 容器），需要本机可执行 `docker` 与 `docker compose`；不适用于裸机或非 Docker 部署。

把下载、校验、写入 `/config`、补齐环境变量与重建整合为交互式流程；支持 `--container NAME --yes` 非交互模式，下载源可用 `--source URL` 或 `--file PATH` 覆盖。

**遇到 Docker Compose 多容器时的处理：**

- 根据选中容器的 Compose 标签定位其 `project`、`service` 与 `config_files`，因此一个 compose 文件里存在多个服务时，**只针对选中的服务**，不触碰其它容器；若检测到 Compose 标签但缺少 `docker compose` 插件会直接中止，避免误按普通容器重建；
- 在 compose 配置目录写入或追加 `docker-compose.override.yml`（后续普通 `docker compose` 也会自动加载），只覆盖该服务的 `NODE_OPTIONS`，保留其原有的其他选项；若已有 override 定义了同一服务或结构不兼容，会提示手动合并并中止，不擅自改写；
- 重建时执行 `up -d --no-deps <service>`，避免连带重启依赖服务；回退时移除该文件中的 `NODE_OPTIONS`（或删除自动生成的 override 文件）再执行 `docker compose up -d --no-deps <service>`；
- 非 Compose 的 `docker run` 容器：先保存权限为 600 的 `*.inspect.backup.json`（含原环境变量），展示（敏感环境变量已脱敏）并确认重建命令后停止并移除旧容器，再按原配置重建；重建仅覆盖常见 `docker run` 参数，healthcheck、links、高级存储选项等需人工核对。

### 🌐 nginx/

供根目录 [`Dockerfile.web`](../Dockerfile.web) 使用，与服务端补丁无关：

- `18-absorb-server.envsh`：按 `SERVER_URL`（旧名 `ABS_UPSTREAM`）生成反代规则；`ABSORB_AT_ROOT=true` 时可在裸地址提供 Absorb。
- `default.conf.template`：Nginx 站点配置模板。

## ✅ 最终验收

1. 容器内语法正确：`docker exec <abs容器名> node --check /config/abs-gzip-patch.js`。
2. API JSON 已压缩（用 `GET`，脚本放行 `HEAD`）：

   ```bash
   TOKEN=$(curl -sS -X POST -H 'Content-Type: application/json' \
     -d '{"username":"<用户名>","password":"<密码>"}' \
     "http://<ABS地址>/api/auth/login" \
     | python -c "import sys,json; print(json.load(sys.stdin)['user']['token'])")
   curl -sS -D - -o /dev/null -H "Authorization: Bearer $TOKEN" \
     -H 'Accept-Encoding: gzip' "http://<ABS地址>/api/items/<ITEM_ID>?expanded=0"
   # 期望 Content-Encoding: gzip、Vary: Accept-Encoding
   ```

3. Play Lite 生效（期望 `x-absorb-play-lite: 1`，输出 `False`）：

   ```bash
   curl --compressed -sS -D - -X POST -H "Authorization: Bearer $TOKEN" \
     -H 'Accept-Encoding: gzip' \
     "http://<ABS地址>/api/items/<ITEM_ID>/play?absorbPlayLite=1" -o /tmp/play.json
   python -c "import json; print('libraryItem' in json.load(open('/tmp/play.json')))"
   ```

4. 音频 Range 仍为 `206` 且不含 `Content-Encoding`；Absorb 的 `[NetPhase]` 日志出现 `encoding=gzip` 与 `playLite=1`。

## 🔗 组合建议

| 场景 | 说明 |
| --- | --- |
| 反代已对 `/api` JSON 开启 gzip | 无需部署；脚本检测已有 `Content-Encoding`，不会二次压缩 |
| 官方客户端 / 未装脚本的服务端 | 不带 `absorbPlayLite=1` 的请求保持原样；服务端忽略该参数并返回完整响应 |
| 停用补丁 | 移除 `NODE_OPTIONS` 中的 `--require /config/abs-gzip-patch.js` 并重建容器；Compose 用户删除 override 文件中对应项后 `docker compose up -d --no-deps <service>` |

## 🛠️ 故障排查

1. 是否用了 `curl -I`（`HEAD` 被放行，改用 `GET`）；响应体是否小于 1 KB 或非 `application/json`；
2. 容器是否已重建，`/config/abs-gzip-patch.js` 与 `NODE_OPTIONS` 是否到位；
3. 分别测容器直连与反代地址，排查代理剥离 `Content-Encoding` / `Vary`；
4. 下载失败时换 `--source URL` 或 `--file 本地路径`；
5. ABS 日志有 `[abs-gzip] install failed` / `stream error` 时，先执行 `node --check /config/abs-gzip-patch.js`，仍异常则移除环境变量回退。

---

<div align="center">

各文件行为可能随 ABS 与 Node.js 版本调整，请以仓库 `main` 分支中的最新文件为准。

</div>
