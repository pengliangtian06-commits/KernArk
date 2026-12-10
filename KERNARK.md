# 构建与部署

## 构建 Linux amd64

使用 Node.js 24.21.0、npm 11.19.0 和 Go 1.27.3。在源码目录先构建前端，再用 Linux 环境编译两个二进制文件。

```sh
cd frontend
npm ci --no-audit --no-fund
npm run build:pro
cd ..
bash scripts/kernark-build.sh
```

生成文件位于 `build/1panel-core` 和 `build/1panel-agent`。脚本从原服务商获取并校验构建所需的 amd64 KVM 辅助程序。VM 管理仍受宿主机的 KVM 可用性和社区版限额约束。

## 在 WSL 并行试用

创建名为 `KernArk-Ubuntu` 的独立 Ubuntu 24.04 发行版并启用 systemd。`prepare` 安装该发行版自己的 Docker，并使用独立网络命名空间和 `slirp4netns`，从 Windows 回环访问 TCP `18081`。当前启动命令只需要在该发行版执行一次。

```powershell
wsl --install Ubuntu-24.04 --name KernArk-Ubuntu --web-download --no-launch
```

在发行版中以 root 身份进入源码目录，运行下列命令。安装基准包使用 [官方 V2 安装说明](https://1panel-dev.github.io/docs/v2/installation/online_installation/)列出的发布源，脚本会核对 v2.6.0 包的 SHA-256。

```sh
curl -fLO https://resource.fit2cloud.com/1panel/package/v2/stable/v2.6.0/release/1panel-v2.6.0-linux-amd64.tar.gz
bash scripts/kernark-wsl.sh prepare
bash scripts/kernark-wsl.sh install ./1panel-v2.6.0-linux-amd64.tar.gz
```

管理员名称为 `kernarkadmin`。在 Windows PowerShell 读取本机保护的初始凭证。

```powershell
wsl -d KernArk-Ubuntu -u root -- cat /etc/kernark/initial-login
```

退出 WSL 后，可在 PowerShell 运行 `wsl -d KernArk-Ubuntu -- sleep infinity`，保持该窗口打开即可继续试用。新构建可用 `bash scripts/kernark-wsl.sh update` 更新本地实例，沿用配置和数据。使用服务器快照备份面板数据可跨版本回退。

检测到本机 `127.0.0.1:7897` 代理可用时，试用环境使用它拉取镜像和访问上游应用资源。离线访问面板、管理已有容器和浏览已部署站点使用本地资源。
