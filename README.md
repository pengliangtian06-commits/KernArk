<p align="center"><img src="frontend/src/assets/images/kernark-mark.png" alt="磐匣KernArk 标志" width="96"></p>

# 磐匣KernArk

磐匣KernArk 是一个开源 Linux 运维面板，可通过浏览器管理 Docker、网站、数据库和备份。

适合在云服务器部署博客与 API、在家庭服务器运行自托管服务，也可以在 WSL2 中搭建本机试用环境。

## 主要功能

| 功能 | 使用场景 |
| --- | --- |
| **Docker 与应用部署** | 管理容器、镜像、网络、存储卷与 Compose 编排，或从应用商店安装应用。 |
| **网站与证书** | 部署静态网站，为应用配置反向代理、域名和 HTTPS，通过 OpenResty 管理基础 WAF。 |
| **数据库与备份** | 管理 MySQL、PostgreSQL 和 Redis 等服务，配置本地备份、定时任务与恢复。 |
| **主机运维** | 查看 CPU、内存、磁盘等状态，使用文件管理、网页终端和日志排查运行问题。 |
| **本地 AI** | 管理 Ollama、模型账号和受支持的智能体，查看可用设备的 GPU 状态。 |

## WSL2 试用

在 Windows 上可使用独立的 Ubuntu 24.04 WSL2 环境。启用 systemd 后，按[构建与部署说明](KERNARK.md)安装，从 Windows 浏览器访问 `127.0.0.1:18081` 下的面板入口。安装完成后，终端会显示完整地址和查看初始凭证的方式。

面板、已有容器和已部署站点可在本地离线使用。首次下载依赖、拉取镜像和同步应用目录需要联网。

## 从源码构建

使用 Node.js 24.21.0、npm 11.19.0 和 Go 1.27.3。先构建前端，再在 Linux 环境生成 amd64 二进制文件。

```sh
cd frontend
npm ci --no-audit --no-fund
npm run build:pro
cd ..
bash scripts/kernark-build.sh
```

在 [构建与部署说明](KERNARK.md) 中查看安装、登录和本地更新步骤。使用问题和功能建议可提交到 [GitHub Issues](https://github.com/pengliangtian06-commits/KernArk/issues)。

[许可证与版权](NOTICE.md)
