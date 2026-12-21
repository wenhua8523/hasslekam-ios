# Hassle Kam. iOS

为浩定制的哈苏风横屏相机，复刻安卓 Hassle Kam. 8.0 Noel 的启动动画、XPAN / X2D II 双机身主界面与功能集。个人自用。

- Bundle ID：`com.hao.hasslekam`，iOS 17+，仅 iPhone 横屏
- 构建：XcodeGen（`project.yml`）+ GitHub Actions 云编译未签名 IPA（`.github/workflows/build-ipa.yml`），自签安装
- 全部素材程序化绘制/合成（冬日拼贴卡、皮革纹理、相机插画、合成音效），未使用原 APK 的图片与音频资源

## 功能

- 首次启动 intro 链：长按红钮 → Yume. 字标吸入红点 → 圣诞挂球拖拽坠落砸雪 → 照片拼贴漂浮 → 语言选择/擦雪 → 功能导览 → 选模式 → LUNA 亮点 → 黑层淡出、雪飘入主界面
- X2D 开机动画：长按红色电源钮 480ms，5.6s 金属 H 扫光 → HASSELBLAD 字标展开
- XPAN classic / modern 双形态、深浅主题；X2D 灰/苔绿机身、4:3 与 16:9 取景
- 真相机：多镜头切换、焦段变焦、点按对焦测光、EV、闪光/手电、前后摄、音量键快门
- 模式：Normal / Fast / LUNA. HQ 4 帧 / LUNA. Night 3-10s 堆栈 / 长曝光光轨 / 双重曝光 / Live 3s 视频；HDR 包围曝光；星芒 4 档；定时自拍
- 19 个内置滤镜 + 二维调色 pad + 强度 + 编辑面板（手动 ISO/快门/WB/对焦、色彩微调、自存滤镜）
- 4 种水印相框、带框保存、保留全幅原图、回看层显影
- 状态持久化，重启恢复上次机身与设置
