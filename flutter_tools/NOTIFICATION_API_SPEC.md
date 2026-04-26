# 通知功能 API 接口规范

## 接口地址
```
GET /api/notifications.json
```

## 请求方式

使用 GET 请求获取通知列表（静态 JSON 文件或动态 API）

**请求示例：**
```
GET https://your-api-domain.com/api/notifications.json
```

**无需请求参数**，返回所有可用通知列表。

## 响应格式

### 成功响应
```json
{
  "code": 200,
  "message": "success",
  "data": [
    {
      "id": "notification_001",
      "title": "新功能上线通知",
      "content": "工具喵 v1.1.0 版本已发布！\n\n本次更新包含以下新功能：\n1. 新增软件自动更新功能\n2. 优化启动速度\n3. 修复已知问题\n\n感谢您的使用！",
      "publishTime": "2026-03-01T10:00:00Z",
      "enabled": true
    },
    {
      "id": "notification_002",
      "title": "重要公告",
      "content": "尊敬的用户：\n\n为了提供更好的服务，我们将在 2026-03-15 进行系统维护，预计维护时间为 2 小时。\n\n维护期间部分功能可能无法使用，敬请谅解。",
      "publishTime": "2026-03-02T14:30:00Z",
      "enabled": true
    },
    {
      "id": "notification_003",
      "title": "使用技巧分享",
      "content": "💡 小技巧：\n\n您知道吗？工具喵支持快捷键操作：\n- Ctrl+Shift+C：快速打开计算器\n- Ctrl+Shift+N：快速创建便签\n- Ctrl+Shift+S：截图工具\n\n更多快捷键请查看帮助文档。",
      "publishTime": "2026-03-03T09:00:00Z",
      "enabled": false
    }
  ]
}
```

### 空通知列表
```json
{
  "code": 200,
  "message": "success",
  "data": []
}
```

### 错误响应
```json
{
  "code": 500,
  "message": "Internal server error",
  "data": null
}
```

## 字段说明

### data 数组元素

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| id | string | 是 | 通知唯一标识符（用于标记已读） |
| title | string | 是 | 通知标题 |
| content | string | 是 | 通知内容（支持换行符 \n） |
| publishTime | string | 是 | 发布时间（ISO 8601 格式） |
| enabled | boolean | 否 | 是否启用该通知（true=显示，false=不显示），默认为 true |

## 通知 ID 规范

通知 ID 必须全局唯一，建议格式：
- `notification_001`
- `notification_2026_03_01_001`
- `notice_feature_update_v1.1.0`

**重要：** 一旦通知发布，ID 不应更改，否则会导致已读状态失效。

## 客户端行为

### 1. 启动时检查
- 应用启动后自动请求通知列表
- 过滤掉 `enabled` 为 `false` 的通知（不显示）
- 过滤掉已读的通知（通过 ID 判断）
- 如果有未读且启用的通知，依次弹窗显示

### 2. 已读标记
- 用户点击"我知道了"按钮后，通知 ID 会被保存到本地
- 下次启动时，该通知不会再显示
- 已读记录存储在客户端本地（SharedPreferences）

### 3. 多条通知处理
- 如果有多条未读通知，会依次显示
- 用户关闭当前通知后，自动显示下一条
- 所有通知都关闭后，弹窗消失

### 4. 通知顺序
- 按照 `publishTime` 从旧到新排序
- 先显示较早发布的通知

### 5. enabled 字段控制
- `enabled: true` - 通知启用，会显示给用户（如果未读）
- `enabled: false` - 通知禁用，不会显示给用户
- 如果 JSON 中没有 `enabled` 字段，默认为 `true`
- 可以通过修改 `enabled` 字段临时关闭某条通知，无需删除

## 静态 JSON 文件示例

**notifications.json:**
```json
{
  "code": 200,
  "message": "success",
  "data": [
    {
      "id": "notification_001",
      "title": "欢迎使用工具喵",
      "content": "感谢您使用工具喵！\n\n这是一款集成了多种实用工具的桌面应用。\n\n如有任何问题或建议，欢迎联系我们。",
      "publishTime": "2026-03-01T10:00:00Z",
      "enabled": true
    },
    {
      "id": "notification_002",
      "title": "临时关闭的通知",
      "content": "这条通知暂时不显示",
      "publishTime": "2026-03-02T10:00:00Z",
      "enabled": false
    }
  ]
}
```

## 部署方式

### 方式 1: 静态文件（推荐）
1. 将 JSON 文件放到 Web 服务器（如 nginx）
2. 确保文件可以通过 HTTP/HTTPS 访问
3. 每次发布新通知时更新 JSON 文件内容

### 方式 2: 动态 API
1. 搭建后端 API 接口
2. 根据需要动态生成通知列表
3. 可以根据用户、版本等条件返回不同通知

## 使用场景

### 1. 版本更新通知
```json
{
  "id": "update_v1.1.0",
  "title": "新版本发布",
  "content": "工具喵 v1.1.0 已发布，包含多项新功能和优化...",
  "publishTime": "2026-03-01T10:00:00Z",
  "enabled": true
}
```

### 2. 系统维护公告
```json
{
  "id": "maintenance_2026_03_15",
  "title": "系统维护通知",
  "content": "我们将在 2026-03-15 进行系统维护...",
  "publishTime": "2026-03-10T09:00:00Z",
  "enabled": true
}
```

### 3. 功能介绍
```json
{
  "id": "feature_intro_shortcuts",
  "title": "快捷键使用指南",
  "content": "工具喵支持多种快捷键操作，提高您的工作效率...",
  "publishTime": "2026-03-05T14:00:00Z",
  "enabled": true
}
```

### 4. 活动推广
```json
{
  "id": "promotion_spring_2026",
  "title": "春季活动",
  "content": "参与我们的春季活动，赢取精美礼品...",
  "publishTime": "2026-03-01T08:00:00Z",
  "enabled": false
}
```
**说明：** 活动结束后，可以将 `enabled` 设置为 `false`，无需删除通知记录。

## 最佳实践

### 1. 通知内容
- 标题简洁明了（建议 10-20 字）
- 内容清晰易懂（建议 50-200 字）
- 支持使用换行符 `\n` 提高可读性
- 可以使用 emoji 增加趣味性 😊

### 2. 发布频率
- 避免频繁发布通知，以免打扰用户
- 重要通知优先
- 建议每周不超过 2-3 条

### 3. 时效性
- 及时清理过期通知
- 维护通知建议提前 3-7 天发布
- 活动通知建议在活动期间保留

### 4. 测试建议
- 发布前在测试环境验证
- 检查 JSON 格式是否正确
- 确认通知 ID 唯一性
- 测试多条通知的显示效果

## 客户端 API 地址配置

在 `lib/services/notification_service.dart` 中修改：
```dart
static const String _notificationApiUrl = 'https://your-api-domain.com/api/notifications.json';
```

## 清除已读记录（测试用）

如需清除所有已读记录进行测试，可以调用：
```dart
await NotificationService.instance.clearReadNotifications();
```

这会清除本地存储的所有已读通知 ID，下次启动时所有通知都会重新显示。

## enabled 字段使用指南

### 什么时候使用 enabled 字段？

`enabled` 字段用于控制通知是否显示，适用于以下场景：

#### 1. 临时关闭通知
当某条通知不再需要显示，但又想保留记录时：
```json
{
  "id": "notification_001",
  "title": "已过期的活动",
  "content": "...",
  "publishTime": "2026-03-01T10:00:00Z",
  "enabled": false
}
```

#### 2. 分阶段发布
准备好通知内容，但暂时不发布：
```json
{
  "id": "notification_future",
  "title": "即将发布的功能",
  "content": "...",
  "publishTime": "2026-03-01T10:00:00Z",
  "enabled": false
}
```
等到合适的时机，将 `enabled` 改为 `true` 即可。

#### 3. A/B 测试
可以创建多个版本的通知，通过 `enabled` 控制显示哪一个：
```json
{
  "id": "notification_version_a",
  "title": "版本 A",
  "content": "...",
  "publishTime": "2026-03-01T10:00:00Z",
  "enabled": true
},
{
  "id": "notification_version_b",
  "title": "版本 B",
  "content": "...",
  "publishTime": "2026-03-01T10:00:00Z",
  "enabled": false
}
```

#### 4. 紧急关闭
如果发现某条通知有问题，可以立即将 `enabled` 设置为 `false`，无需删除：
```json
{
  "id": "notification_error",
  "title": "有问题的通知",
  "content": "...",
  "publishTime": "2026-03-01T10:00:00Z",
  "enabled": false
}
```

### enabled 字段的优势

1. **保留历史记录** - 不需要删除通知，方便追溯
2. **快速开关** - 只需修改一个字段，无需删除整条记录
3. **可恢复** - 如果需要重新启用，只需改回 `true`
4. **向后兼容** - 如果 JSON 中没有 `enabled` 字段，默认为 `true`

### 注意事项

- `enabled: false` 的通知不会显示给用户，即使用户从未读过
- 已读的通知即使 `enabled: true` 也不会再次显示（除非清除已读记录）
- 建议保留 `enabled: false` 的通知至少 30 天，以便追溯和统计
