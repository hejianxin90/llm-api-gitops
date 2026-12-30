# Argo CD AppProject：GitOps 项目隔离与权限边界

## 1. 学习目标

理解 Argo CD AppProject 的作用，并为 `llm-api` 创建专用 Project，限制应用的配置来源、部署目标和 Kubernetes 资源类型。

完成本课后，应能够：

- 解释 AppProject 与 Application 的关系。
- 配置允许使用的 Git 仓库。
- 配置允许部署的 Kubernetes 集群和 Namespace。
- 配置允许创建的资源类型。
- 验证合法配置和越权配置的处理结果。

## 2. AppProject 是什么

AppProject 是 Argo CD 用来组织和约束 Application 的资源。

可以理解为：

- Application：描述一个应用从哪里读取配置、部署到哪里。
- AppProject：规定这个 Application 可以从哪里读取配置、部署到哪里，以及可以管理哪些资源。

一个 Application 必须关联一个 AppProject。之前使用的 `default` 是 Argo CD 默认提供的 Project。

生产环境不建议让所有应用长期共用一个权限宽泛的 `default` Project。

## 3. 三类核心权限边界

### 3.1 Source Repositories

`sourceRepos` 限制 Application 可以从哪些 Git 仓库读取配置。

本项目只允许：

`https://github.com/hejianxin90/llm-api-gitops.git`

### 3.2 Destinations

`destinations` 限制 Application 可以部署到哪个 Kubernetes 集群和 Namespace。

本项目只允许：

- 集群：`https://kubernetes.default.svc`
- Namespace：`llm-api`

这可以避免 Application 意外部署到 `default`、`kube-system` 或其他 Namespace。

### 3.3 Resource Allowlist

资源白名单分为两类：

- `clusterResourceWhitelist`：允许管理哪些集群级资源。
- `namespaceResourceWhitelist`：允许管理哪些 Namespace 级资源。

本项目不需要管理集群级资源，因此集群级白名单保持为空。

Namespace 级白名单只开放业务所需的资源类型，例如：

- ConfigMap
- Service
- PersistentVolumeClaim
- Deployment
- StatefulSet
- HorizontalPodAutoscaler
- Job

注意：白名单限制的是资源类型，不代表自动授予 Kubernetes RBAC 权限。AppProject 与 Kubernetes RBAC 是不同层面的控制。

## 4. 创建专用 Project

创建 `argocd/projects/llm-api-project.yaml`：

```yaml
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: llm-api-project
  namespace: argocd
spec:
  description: Project boundary for llm-api GitOps application

  sourceRepos:
    - https://github.com/hejianxin90/llm-api-gitops.git

  destinations:
    - server: https://kubernetes.default.svc
      namespace: llm-api

  clusterResourceWhitelist: []

  namespaceResourceWhitelist:
    - group: ""
      kind: ConfigMap
    - group: ""
      kind: Service
    - group: ""
      kind: PersistentVolumeClaim
    - group: apps
      kind: Deployment
    - group: apps
      kind: StatefulSet
    - group: autoscaling
      kind: HorizontalPodAutoscaler
    - group: batch
      kind: Job
```

## 5. Application 关联专用 Project

修改 `argocd/llm-api-application.yaml`：

将：

```yaml
project: default
```

修改为：

```yaml
project: llm-api-project
```

其他字段保持不变，尤其不要修改 Git 仓库、分支、路径、目标集群和 Namespace。

## 6. 工作原理

Application 关联 `llm-api-project` 后，Argo CD 会根据 Project 规则检查：

1. Git 仓库是否在 `sourceRepos` 中。
2. 目标集群和 Namespace 是否在 `destinations` 中。
3. Application 要管理的资源类型是否在白名单中。

不符合规则的配置不能正常通过 Project 约束。

AppProject 不会替代 Kubernetes RBAC，也不会自动为用户或 ServiceAccount 创建 Kubernetes 权限。

## 7. 验证标准

- `llm-api-project` 存在。
- Source Repository 与预期一致。
- Destination 只允许 `llm-api`。
- 集群级资源白名单为空。
- Namespace 级资源白名单包含业务所需资源。
- Application 的 project 为 `llm-api-project`。
- Application 最终状态为 Synced / Healthy。
- Deployment、Redis StatefulSet、PVC 和 HPA 保持正常。

## 8. 生产环境注意事项

- 不要直接删除正在使用的 AppProject。
- 修改白名单前，先确认 GitOps 仓库中实际管理的资源类型。
- 不要把 `*` 作为生产环境的默认资源白名单。
- 不要把 AppProject 当作 Kubernetes RBAC 的替代品。
- 修改 Project 后，应同时检查 Application 状态和业务资源状态。
