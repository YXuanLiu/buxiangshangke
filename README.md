# 不想上课 — 福建理工大学随身课表与教务助手

专为福建理工大学定制的 Android 课程表与教务一体化应用，直连学校官方 **WebVPN (`webvpn.fjut.edu.cn`)** 与 **统一身份认证 (`CAS`)**，对接**新正方教务管理系统 V9**。

## 核心功能
- **双层无感自动登录**：自动完成 WebVPN + 统一身份认证登录，密码采用 Android Keystore 硬件加密仅保存在手机本地，支持离线秒开课表。
- **每周课程表查看**：支持第 1～19 周左右滑动切换与顶部周次速跳，完整解析单双周、多段区间周次，自动根据校历计算当前教学周，底部独立展示实践课与网络课程，并支持添加自定义课程。
- **主页概览与每日名言**：展示当日课程时间轴（进行中/倒计时/已下课）、近期考试倒计时提醒，以及每日自动更新的中英双语名言卡片。
- **考试安排查询**：自动拉取全学期考场、考试时间、校区、座位号与剩余天数倒计时。
- **成绩查询与 GPA 统计**：支持按全部学期或单学期筛选，自动计算平均学分绩点（GPA）、加权平均分与已获总学分。
- **学校选课界面接入**：内嵌学校自主选课与课程预选界面，自动共享登录态，支持电脑宽屏/手机视图一键切换。
- **主题与动态/视频背景定制**：默认苍霞青绿主色，内置 8 套协调主题色 + 自由取色器，内置 6 种动态背景（流动波浪、漂浮光粒、渐变流光、樱花飘落、静谧星空、纯净渐变），并支持从相册选择**自定义图片**或**自定义循环视频**作为全局背景。

## 本地构建说明（Windows PowerShell）

```powershell
$devRoot = "D:\AndroidDev"
$jdkHome = (Get-ChildItem "$devRoot\jdk" -Directory | Select-Object -First 1).FullName
$env:JAVA_HOME = $jdkHome
$env:ANDROID_HOME = "$devRoot\android-sdk"
$env:ANDROID_SDK_ROOT = "$devRoot\android-sdk"
$env:GRADLE_USER_HOME = "$devRoot\.gradle"
$env:Path = "D:\Git\cmd;$jdkHome\bin;$devRoot\flutter\bin;$devRoot\android-sdk\platform-tools;$env:Path"

flutter build apk --release
```
