# 应用锁定状态 API 接口规范

## 接口地址
```
GET /tools/app-status.json
```

## 功能说明

此接口用于控制应用是否可以正常使用。后端可以通过修改 JSON 文件来远程停用应用。

**重要特性:**
- 如果网络无法连接或请求超时，应用会**允许正常使用**
- 只有在成功连接到服务器且服务器明确返回停用状态时，才会锁定应用
- 这样可以确保离线用户不受影响

## 请求方式

使用 GET 请求获取应用状态（静态 JSON 文件）

**请求示例：**
```
GET https://example.com/tools/app-status.json
```

**无需请求参数**

**超时设置:** 5 秒（超时后允许正常使用）

## 响应格式

### 应用正常使用（默认状态）
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": true,
    "reason": "",
    "message": "",
    "contactUrl": null
  }
}
```

### 应用已停用
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": false,
    "reason": "软件已停用",
    "message": "该软件已被管理员停用。\n\n停用原因：违反使用协议\n\n如有疑问，请联系客服了解详情。",
    "contactUrl": "https://example.com/contact"
  }
}
```

### 错误响应（允许正常使用）
```json
{
  "code": 500,
  "message": "Internal server error",
  "data": null
}
```

**注意:** 任何非 200 的 code 都会被视为无法确认状态，应用会允许正常使用。

## 字段说明

### data 对象

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| isEnabled | boolean | 是 | 应用是否启用（true=正常使用, false=已停用） |
| reason | string | 是 | 停用原因标题（简短描述） |
| message | string | 是 | 详细说明（支持换行符 \n） |
| contactUrl | string | 否 | 联系方式链接（可选，用于用户了解详情） |

## 客户端行为

### 1. 启动时检查
- 应用启动 5 秒后自动检查锁定状态
- 检查优先级：**锁定检查 → 更新检查 → 通知检查**
- 超时时间：5 秒

### 2. 网络异常处理
- 网络无法连接 → 允许正常使用
- 请求超时（>5秒） → 允许正常使用
- HTTP 状态码非 200 → 允许正常使用
- 响应 code 非 200 → 允许正常使用
- JSON 解析失败 → 允许正常使用

### 3. 应用被锁定时
- 显示锁定提示对话框
- 对话框不可关闭（不能点击外部或按返回键关闭）
- 提供两个按钮：
  - **"了解详情"** - 打开 contactUrl 链接（如果提供），然后退出应用
  - **"退出应用"** - 直接退出应用
- 用户只能选择退出，无法继续使用

### 4. 应用正常时
- 继续正常的启动流程
- 检查软件更新
- 检查通知

## 使用场景

### 场景 1: 正常运营（默认）
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": true,
    "reason": "",
    "message": "",
    "contactUrl": null
  }
}
```

### 场景 2: 临时维护
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": false,
    "reason": "系统维护中",
    "message": "系统正在进行紧急维护，预计维护时间：2026-03-05 14:00 - 16:00\n\n维护期间暂时无法使用，给您带来不便敬请谅解。\n\n维护完成后将自动恢复正常。",
    "contactUrl": "https://example.com/maintenance-notice"
  }
}
```

### 场景 3: 违规停用
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": false,
    "reason": "账号已被停用",
    "message": "您的账号因违反用户协议已被停用。\n\n违规原因：多次恶意使用\n\n如有异议，请联系客服申诉。",
    "contactUrl": "https://example.com/appeal"
  }
}
```

### 场景 4: 版本过旧强制升级
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": false,
    "reason": "版本过旧，需要升级",
    "message": "您当前使用的版本过旧，已不再支持。\n\n请下载最新版本后继续使用。\n\n点击"了解详情"前往下载页面。",
    "contactUrl": "https://example.com/download"
  }
}
```

### 场景 5: 服务到期
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": false,
    "reason": "服务已到期",
    "message": "您的服务已到期，无法继续使用。\n\n如需续费，请联系客服。",
    "contactUrl": "https://example.com/renew"
  }
}
```

## 部署方式

### 方式 1: 静态文件（推荐）
1. 将 JSON 文件放到 Web 服务器（如 nginx）
2. 确保文件可以通过 HTTP/HTTPS 访问
3. 需要停用应用时，修改 `isEnabled` 为 `false` 并更新说明
4. 需要恢复时，修改 `isEnabled` 为 `true`

**nginx 配置示例:**
```nginx
location /tools/app-status.json {
    root /var/www/html;
    add_header Cache-Control "no-cache, no-store, must-revalidate";
    add_header Pragma "no-cache";
    add_header Expires "0";
}
```

### 方式 2: 动态 API
1. 搭建后端 API 接口
2. 根据需要动态返回锁定状态
3. 可以根据用户 ID、版本号、地区等条件返回不同状态

## 最佳实践

### 1. 停用前通知
- 提前通过通知功能告知用户
- 说明停用原因和时间
- 提供申诉或联系方式

### 2. 停用原因清晰
- reason 字段简短明了（10-20 字）
- message 字段详细说明（50-200 字）
- 使用换行符 `\n` 提高可读性

### 3. 提供联系方式
- 始终提供 contactUrl
- 链接指向有效的联系页面
- 确保用户能够获得帮助

### 4. 测试建议
- 停用前在测试环境验证
- 确认 JSON 格式正确
- 测试网络异常情况
- 验证对话框显示效果

### 5. 缓存控制
- 设置 `Cache-Control: no-cache`
- 确保客户端获取最新状态
- 避免 CDN 缓存此文件

## 客户端 API 地址配置

在 `lib/services/app_lock_service.dart` 中修改：
```dart
static const String _appStatusApiUrl = AppConfig.appStatusUrl;
```

## 安全建议

1. **HTTPS**: 生产环境建议使用 HTTPS
2. **访问控制**: 限制 API 访问频率
3. **日志记录**: 记录停用操作日志
4. **备份机制**: 保留历史配置备份
5. **紧急恢复**: 准备快速恢复方案

## 检查流程图

```
应用启动
    ↓
等待 5 秒
    ↓
检查锁定状态 (超时 5 秒)
    ↓
    ├─ 网络异常/超时 → 允许正常使用 → 检查更新 → 检查通知
    ├─ isEnabled = true → 允许正常使用 → 检查更新 → 检查通知
    └─ isEnabled = false → 显示锁定弹窗 → 用户退出应用
```

## 注意事项

1. **离线用户友好**: 网络异常时不影响使用
2. **不可绕过**: 锁定对话框无法关闭，只能退出
3. **优先级最高**: 锁定检查优先于更新和通知
4. **快速响应**: 5 秒超时确保不影响启动速度
5. **清晰提示**: 停用原因和联系方式必须明确

## 示例文件

**app-status.json (正常状态):**
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "isEnabled": true,
    "reason": "",
    "message": "",
    "contactUrl": null
  }
}
```

将此文件部署到服务器，应用即可正常使用。需要停用时，修改 `isEnabled` 为 `false` 并填写停用原因即可。
