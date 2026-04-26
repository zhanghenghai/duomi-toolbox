# 软件更新 API 接口规范

## 接口地址
```
GET /api/update/check
或
GET /tools/app-update.json (静态 JSON 文件)
```

## 请求方式

### 方式 1: GET 请求（静态 JSON 文件）
适用于简单场景，直接返回最新版本信息，客户端自行判断是否需要更新。

**请求示例：**
```
GET https://example.com/tools/app-update.json
```

**无需请求参数**，客户端会自动比较版本号。

### 方式 2: POST 请求（动态 API）
适用于需要后端根据客户端版本动态返回数据的场景。

**Headers:**
```
Content-Type: application/json
```

**Body (JSON):**
```json
{
  "currentVersion": "1.0.0",
  "platform": "windows"
}
```

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| currentVersion | string | 是 | 客户端当前版本号 |
| platform | string | 是 | 操作系统平台 (windows/macos/linux) |

## 响应格式

### 成功响应 (有更新)
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "latestVersion": "1.1.0",
    "releaseDate": "2026-03-01T10:00:00Z",
    "fileSize": 45678912,
    "fileSizeFormatted": "43.5 MB",
    "downloadUrl": "https://example.com/downloads/FlutterTools_v1.1.0_Setup.exe",
    "releaseNotes": [
      {
        "type": "feature",
        "description": "新增软件自动更新功能"
      },
      {
        "type": "feature",
        "description": "优化启动速度"
      },
      {
        "type": "fix",
        "description": "修复某些情况下崩溃的问题"
      },
      {
        "type": "improvement",
        "description": "改进用户界面体验"
      }
    ],
    "changelog": "## 新功能\n- 新增软件自动更新功能\n- 优化启动速度\n\n## 问题修复\n- 修复某些情况下崩溃的问题\n\n## 优化改进\n- 改进用户界面体验"
  }
}
```

**注意：** 
- 使用 GET 请求时，JSON 中**不需要**包含 `currentVersion` 和 `hasUpdate` 字段
- 客户端会自动获取当前版本号并比较判断是否有更新

### 错误响应
```json
{
  "code": 500,
  "message": "Internal server error",
  "data": null
}
```

## 静态 JSON 文件示例

如果使用 GET 请求访问静态 JSON 文件，文件内容示例：

**app-update.json:**
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "latestVersion": "1.1.0",
    "releaseDate": "2026-03-01T10:00:00Z",
    "fileSize": 45678912,
    "fileSizeFormatted": "43.5 MB",
    "downloadUrl": "https://example.com/downloads/FlutterTools_v1.1.0_Setup.exe",
    "releaseNotes": [
      {
        "type": "feature",
        "description": "新增软件自动更新功能"
      },
      {
        "type": "fix",
        "description": "修复某些情况下崩溃的问题"
      }
    ],
    "changelog": "## 新功能\n- 新增软件自动更新功能\n\n## 问题修复\n- 修复某些情况下崩溃的问题"
  }
}
```

**部署方式：**
1. 将 JSON 文件放到 Web 服务器（如 nginx）
2. 确保文件可以通过 HTTP/HTTPS 访问
3. 每次发布新版本时更新 JSON 文件内容

## 字段说明

### data 对象

| 字段 | 类型 | 说明 |
|------|------|------|
| latestVersion | string | 最新版本号 (格式: x.y.z) |
| releaseDate | string | 发布时间 (ISO 8601 格式) |
| fileSize | number | 文件大小 (字节) |
| fileSizeFormatted | string | 格式化的文件大小 (如: "43.5 MB") |
| downloadUrl | string | 下载地址 (完整的 HTTPS URL) |
| releaseNotes | array | 更新日志列表 |
| changelog | string | Markdown 格式的完整更新日志 |

**注意：** 使用 GET 请求时，以下字段由客户端自动生成，无需在 JSON 中提供：
- `currentVersion` - 客户端当前版本号
- `hasUpdate` - 是否有更新（通过版本号比较得出）

### releaseNotes 数组元素

| 字段 | 类型 | 说明 |
|------|------|------|
| type | string | 更新类型: "feature"(新功能) / "fix"(问题修复) / "improvement"(优化改进) |
| description | string | 更新描述 |

## 版本号比较规则

版本号格式: `major.minor.patch` (如: 1.2.3)

比较规则:
1. 先比较 major (主版本号)
2. 再比较 minor (次版本号)
3. 最后比较 patch (修订号)

示例:
- 1.1.0 > 1.0.0 (有更新)
- 1.0.1 > 1.0.0 (有更新)
- 1.0.0 = 1.0.0 (无更新)
- 2.0.0 > 1.9.9 (有更新)

## 安全建议

1. **HTTPS**: downloadUrl 必须使用 HTTPS 协议
2. **文件校验**: 建议添加文件 MD5/SHA256 校验字段
3. **签名验证**: 建议对安装包进行数字签名
4. **访问控制**: 建议添加 API 访问频率限制

## 扩展字段 (可选)

如需更完善的功能，可以添加以下字段:

```json
{
  "data": {
    // ... 现有字段 ...
    "md5": "abc123...",
    "sha256": "def456...",
    "minVersion": "1.0.0",
    "forceUpdate": false,
    "updateUrl": "https://example.com/update-info"
  }
}
```

| 字段 | 类型 | 说明 |
|------|------|------|
| md5 | string | 文件 MD5 校验值 |
| sha256 | string | 文件 SHA256 校验值 |
| minVersion | string | 最低支持版本 (低于此版本必须更新) |
| forceUpdate | boolean | 是否强制更新 |
| updateUrl | string | 更新详情页面 URL |
