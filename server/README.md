# AgroLog Go Server + WebUI

零外部依赖的 Go 语言全功能服务端（纯标准库 + `//go:embed` 内嵌 WebUI），直接读写与 Android / Windows 客户端完全一致的 WebDAV 目录结构（`items/*.json`、`resources/*`、`locks/*.lock`），实现 **Web 端与客户端零转换实时双向同步**。

## 快速启动

### 方式 1：本地编译运行（Go 1.22+）
```bash
cd server
go build -o agrolog-server .
./agrolog-server -addr :8080 -data ./agro_log_data -user admin -pass yourpass
```

### 方式 2：Docker Compose
```bash
cd server
docker compose up -d --build
```

## 访问地址

- **WebUI**：`http://<服务器IP>:8080/`
- **WebDAV 同步地址**（填入 Android/Windows AgroLog 设置）：
  - `http://<服务器IP>:8080/AgroLog`（或 `/webdav`）
- **健康检查**：`GET /api/health`

## 支持的环境变量 / 启动参数

| 参数 | 环境变量 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `-addr` | `AGROLOG_ADDR` | `:8080` | HTTP 监听地址 |
| `-data` | `AGROLOG_DATA` | `./agro_log_data` | 数据与 WebDAV 根目录 |
| `-user` | `AGROLOG_USER` | `""` | 可选 Basic Auth 用户名 |
| `-pass` | `AGROLOG_PASS` | `""` | 可选 Basic Auth 密码 |

## 安全建议

服务端默认监听 HTTP 明文端口；若在公网访问，请务必放在 HTTPS 反向代理（Caddy / Nginx / Cloudflare Tunnel）之后，并开启 `AGROLOG_USER` / `AGROLOG_PASS`。
