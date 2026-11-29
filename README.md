# FlashCards

登录后，在新建或编辑卡片时点击「AI 填充答案」。功能只将问题发送给配置的模型服务。生成结果填入答案框，核对后点击「保存卡片」即可。

## 部署 AI 填充

1. 在模型服务商处创建 API Key，并选择账户有权限调用的对话模型。使用硅基流动时，请以控制台显示的可用模型和价格为准。
2. 在 FlashCards 使用的 Supabase 项目中打开 **Edge Functions → Secrets**，添加以下变量。API Key 只填在 Supabase，避免将其写入网页、仓库或聊天。

   | 变量 | 值 |
   | --- | --- |
   | `AI_API_KEY` | 模型服务商签发的 API Key |
   | `AI_MODEL` | 服务商提供的完整模型 ID |
   | `AI_CHAT_COMPLETIONS_URL` | OpenAI 兼容的 HTTPS Chat Completions 完整地址。省略时使用 `https://api.siliconflow.cn/v1/chat/completions` |

3. 从仓库根目录运行以下命令。将 `PROJECT_REF` 替换为网页连接的 Supabase 项目编号。

   ```sh
   supabase login
   supabase functions deploy ai-fill-answer --project-ref PROJECT_REF --no-verify-jwt
   ```

   该部署选项由函数自行处理认证。函数在调用模型前会通过同一 Supabase 项目的 Auth API 验证当前用户的访问令牌，并拒绝未登录和匿名用户。

4. 发布包含新版网页的 GitHub Pages 分支。在「我的」页面检查并更新至 v2.4.6。登录后用一张测试卡片生成答案，核对结果后再保存。

部署无需执行数据库迁移。更换服务商或模型时，在 Supabase 中更新上述变量即可。
