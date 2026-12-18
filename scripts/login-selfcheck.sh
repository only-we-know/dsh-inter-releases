#!/bin/sh
# DeepSeek Harness 登录自检（不打开浏览器、不会真正登录）
# 用与桌面端完全相同的请求头调用账号登录第一步；返回 200 且带 authorize_url 即说明
# 当前网络与账号服务正常，应用内点「登录」会照常打开浏览器。
set -eu
curl -sS --http2 --max-time 20 -o /tmp/dsh-login-selfcheck.json -w 'HTTP %{http_code}\n' \
  -X POST 'https://platform.deepseek.com/auth-api/v0/dsh/auth_init' \
  -H 'content-type: application/json' \
  -H 'x-client-platform: desktop-mac' \
  -H 'x-client-version: 0.2.2-rc.2' \
  -H 'x-client-locale: zh_CN' \
  -H 'x-client-timezone-offset: 28800' \
  -H 'x-client-bundle-id;' \
  --data '{"code_challenge":"E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM","code_challenge_method":"S256","state":"selfcheck-0000000000000000","redirect_uri":"http://127.0.0.1:53987/oauth/callback","locale":"zh_CN","login_source":"desktop"}'
cat /tmp/dsh-login-selfcheck.json
echo
