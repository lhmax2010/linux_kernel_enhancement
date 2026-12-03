1. 不使用工作目录以外的文件（配置、脚本、数据等）。系统已安装的工具本身（gbs、depanneur、编译器、git 等）不在此限。
2. 生成的所有东西都必须在工作目录内。

## 任务16：resourced sandbox 推送（PM授权）

- 用户认可任务15九个补丁，核实fread_str调用约定正确后，允许在`platform/core/system/resourced`新建`refs/heads/sandbox/lhmax2025/kernel_optimization`，仅推`94d346c306233803661e8eab8557596549d82be4`；推前要求分支不存在且tizen仍为`82e79c09ea80c1977dfb27d3752577c74340f9bc`，推后核对SHA。本次上述条件满足，普通推送成功。
- 本条覆盖任务15的“本任务不推Gerrit”历史限制；不允许force、refs/for或其他目标，不改变内核sandbox。后续resourced修复仍由本项目维护并经PM审核后推送。

## 任务15：resourced维护与本地构建（PM裁决）

resourced的修复由本项目自行维护，sandbox分支名与内核保持一致：platform/core/system/resourced的sandbox/lhmax2025/kernel_optimization。用户已授权创建该分支，但本任务不推Gerrit，推送在PM审核补丁后另行下达。

本任务允许沿用任务12机制由代理在独立tmux会话启动单包构建；唯一前台sudo -v由用户自行认证，代理不直接sudo、不处理密码、不发信号。采用独立构建根和已有配置隔离、日志/进程组/残留规则。公开补丁、构建证据与分析仅涉及Tizen公开resourced代码；产品板详细结果仅留vendor_local，GitHub只登记一行概括。

## 任务13：内部sandbox快进推送与perf裁决（2026-11-04）

- PM裁决：perf 并行数 -j20 来自 spec 自身，为保持本地构建与镜像构建一致，不修改 spec；作为已知偏差记录，后续本地构建沿用。本项覆盖此前要求后续显式限制perf JOBS的待办，仅适用于此已知perf偏差，不放宽其他并行度规则。
- PM最新裁决（替换此前新分支方案）：不新建任何sandbox分支，直接快进更新platform/kernel/linux-rpi的sandbox/lhmax2025/kernel_optimization，从0fac5de6a63091d141ad1cd3ed9d9e92b8dde708到b11f669e0cb1c1e26d878430b998d6486c5476a1。干净基线以提交号0fac5de6保留，构建干净基线镜像必须显式指定该提交，不使用分支最新值。推前远端必须等于原SHA，并确认祖先关系和无后缀spec；否则停止。推后复核目标SHA。本条覆盖此前保持旧分支SHA不变及等待新ref确认的要求。
- 仅普通推送已核对的无后缀提交，不推refs/for/*、不force、不改写已推送提交；不构建、不连接开发板、不触发Quickbuild、不sudo。内部提交标题和详细出镜像说明仅保存在vendor_local，不进GitHub。

## 任务9：用户终端启动构建（2026-11-03，PM裁决）

**任务9续跑三裁决（覆盖本节下方旧的启动主体限制）：** 用户 2026-11-03 授权由代理启动 run_task9_build.sh 并监控。代理本人仍不直接执行任何 sudo 命令，不输入、不索要、不记录任何密码，不配置 askpass/sudoers，不向任何进程发信号。脚本中唯一的 sudo -v 由用户在 tmux 窗口里自行认证；其余 sudo 是 GBS 自身行为。

- 启动须先确认 `/usr/bin/tmux` 可用；不可用就停止并报告“需要用户安装 tmux”，不自行安装。使用既定 socket `temp/task9/tmux.sock`、会话 `lko-task9` 分离启动，脚本及原有隔离/进程组规则不变。认证提示由用户连接会话处理，最多等待30分钟，不重跑或清理旧文件。
- PM 2026-11-04补充：用户完成认证后，preflight=OK、supervisor存活、kernel=RUNNING即满足恢复监控前提；源码导出可长时间静默，不以短间隔日志增长作为恢复门槛。仍每10分钟检查，记录本任务进程组中的git/tar/gzip/xz/rpmbuild/clang等工作进程；原有连续30分钟日志不增长且进程组存活的停止条件不变。全新构建根的“No local package repository for arch armv7l”为正常提示；modules实际kernel-devel来源仍须核验。不得重新启动原脚本。

- 三阶段全部OK后按14的计划核验；工具链不符则产物作废并停止，模块依赖来源不符则明确标记并继续其余核验。仍不推Gerrit、不触发QB、不连接开发板、不访问vendor_local。

以下为续跑二历史授权，启动主体与等待用户报告结束的条件以本轮裁决为准：

GBS 内部的 sudo 调用（depanneur 的 sudo /usr/bin/build、认证维持 sudo /bin/echo -n、chroot/挂载等）允许，但只能由用户在自己的终端启动脚本时发生，沿用任务2的做法：脚本开头前台执行一次 /usr/bin/sudo -v 由用户认证，之后后台运行。你本人仍然不运行脚本、gbs、导出、构建或任何 sudo，不发信号。

- 本授权仅允许用户运行`scripts/run_task9_build.sh`，顺序为内核→linux-tizen-modules-source→linux-tizen-modules，armv7l，同一`temp/task9/GBS-ROOT-LKO-BASE01`，配置只读引用`config/gbs_llvm.conf`。不推Gerrit、不触发QB、不连接或部署开发板，不使用vendor_local。
- 代理仅编写脚本、执行bash -n和已有shellcheck的静态检查；本轮不运行脚本或其中任何构建入口。root用户跳过前台sudo -v；除此之外脚本没有直接sudo调用。GBS自己的sudo/挂载/chroot仍属于上述用户启动授权。
- 沿用任务2的独立进程组、控制终端、HOME/GIT_CONFIG_NOSYSTEM/GBP_CONF_FILES隔离、不改umask、负载上限和工作区外写入记录规则。建议用户在tmux中保持终端会话；发现凭据提示停止后续调度、不输入或重试；当前组最多观察五分钟后报告，不发信号，可能仍存活的原始日志保留。
- 脚本只构建，不做产物核验。工具链22.1.8、实际kernel-devel依赖身份、vermagic/CRC、配置和部署包验收在用户报告结束后执行。出现ALL-END或三个GBS返回0均不等于产物已验收。

## 板上常规授权（2026-10-30，PM裁决）

以下授权覆盖历史条目中对应的限制；按各项前提执行，已授权事项不再逐次申请，其余规则不变。第3–6项为用户2026-10-30补充授权。

1. 临时perf：按任务5c的流程，把同一次QB构建的perf和板上缺少的依赖库推送到/opt/usr下的任务专用目录运行；LD_LIBRARY_PATH、HOME、TMPDIR只指向该目录；用完删除整个目录并核对df、/proc/mounts前后一致；不安装RPM、不remount、不写根文件系统。
2. 运行时参数：实验中可直接修改/proc/sys和/sys下的可写参数（如调频策略、lowmem_reserve_ratio、min_ttl_ms）；修改前记录原值，实验结束后恢复并回读确认，全部写进实验报告；同一块板上不并行做两组参数实验。
3. zram运行时重配：swapoff、zram reset、设置comp_algorithm/algorithm_params、设置disksize、mkswap、swapon按运行时参数处理；修改前记录原算法、disksize和swap状态，实验结束后恢复并回读确认。
4. 重启：实验需要时可通过sdb重启开发板。每次重启前记录原因和重启编号；重启后等待sdb重新连上，超时（10分钟）就停下报告，不做任何其他补救操作。
   - 用户2026-11-02已在开发机验证的重连流程：重启后每10秒一轮，先`sdb disconnect 192.168.108.26:26101`（忽略返回值），再`sdb connect`，再用`timeout 15`执行一条只读shell命令探测。连续3轮失败且宿主`timeout 5 bash -c '</dev/tcp/192.168.108.26/26101'`确认端口可连时，先执行`sdb devices`，仅确认列表无其他设备后执行`sdb kill-server`及`sdb start-server`，再继续轮询。每次重启最多重启宿主SDB服务2次；有其他设备则不重启，记录后继续轮询。总时限仍为10分钟，超时停止。此授权仅针对宿主SDB服务，不允许操作其他进程或板上服务；单轮耗时超过10秒时串行完成、不并发，截止时按剩余时限收紧命令超时。

5. 开机自动配网服务：允许为安装该服务执行一次remount读写，只写入该服务的unit文件和脚本（具体路径在安装任务中登记），装完恢复只读；除此之外仍不改根文件系统、不安装或卸载RPM。刷新镜像后的一次性准备（remount、osu --resize、卸载wlandrv-plugin-tizen/mesa/coregl、首次配网）由用户执行。
   - 任务23追加决定（2026-11-05）：从下一次刷机起，板子准备只做扩分区和安装lko-net-setup，不再卸载wlandrv-plugin-tizen、HAL mesa、coregl。覆盖本项前述历史准备流程中的卸载做法；正式测量前重刷官方镜像并重采。当前板本轮不装包、不改display-manager。
   - 重启后根分区默认只读（见 r6 的 03_display_inspect 证据，此前的 rw 来自用户刷机后的一次性 remount）；今后任何根分区写入都须在授权范围内先 remount rw，写完恢复 ro 并回读。
   - 任务6 r2（2026-11-02）实际安装登记：`/usr/local/sbin/lko-net-setup.sh`（0755）、`/etc/systemd/system/lko-net-setup.service`（0644）；enable创建`/etc/systemd/system/multi-user.target.wants/lko-net-setup.service`，指向`/etc/systemd/system/lko-net-setup.service`。本次 / 原本为 rw，未执行 remount；前后均rw,relatime。只安装/enable，未start、未手动执行脚本、未重启。
   - PM 2026-11-02替代验收仅适用于本次任务6恢复：不要求板上systemd-analyze；以LoadState=loaded、LoadError为空、UnitFileState=enabled、is-enabled=enabled、enable链接正确及reload后无该unit警告/错误为准。任一不符须disable、删除两文件、daemon-reload并确认恢复；安装前/若为ro则停止第二部分，不remount。本次验收通过；第一次重启验证需要用户在场。
   - 任务7（2026-11-02，用户确认在场后）：仅把/usr/local/sbin/lko-net-setup.sh与/etc/systemd/system/lko-net-setup.service的SMACK标签从User::Shell改为`_`，分别与/usr/sbin/ip、connman.service一致，chsmack -a后回读通过；文件内容SHA未变，未改其他对象标签。daemon-reload后loaded/enabled。
6. 只替换内核：实验内核变体可只替换boot分区中的内核映像、设备树和模块分区，用户态不变。前提：第一次替换前先完成只读调研并由PM审核替换和回退方案；每次替换前备份当前可用的内核文件并核对哈希；替换后核对uname、/proc/version和内核配置；新内核起不来且无法自动回退时停下报告，由用户处理。
   部署方式按 11_board_boot_chain.md 中的 PM 审核结论（2026-11-02）执行；模块分区仅在写入新版本目录期间 remount 读写，写完恢复只读并回读。


7. 测量小程序（用户2026-11-02授权）：Codex自行编写和编译的测量程序（源码入库$WS/tools/或$WS/scripts/），可临时推送到/opt/usr下的任务目录运行，用完删除并核对；不常驻，不写其他路径。
8. 测试应用（用户2026-11-02授权）：为标准场景在/opt安装和卸载测试应用；每次记录包名、版本、安装包SHA-256和安装/卸载命令输出。
9. journald配置（用户2026-11-02授权）：允许写入/etc/systemd/journald.conf.d/50-lko.conf，仅用于调整日志容量；路径和内容在安装时登记。
   - 任务7 r3实际登记：目录/etc/systemd/journald.conf.d（0755），文件/etc/systemd/journald.conf.d/50-lko.conf（0644），内容为两行`[Journal]`、`SystemMaxUse=64M`（末行换行）。SHA-256 `af93a4657b122ff5aff84aaae90ce03b94747155954e04f6a539bf83445b8f5e`。目录/文件SMACK标签均由User::Shell设为`_`，与/etc/systemd/journald.conf相同；只写配置，未restart/reload journald；随后获准整机重启但SDB等待600秒超时，运行时新上限未能回读确认。

10. 实验期间可临时停用 display-manager（用户2026-11-02同意）：systemctl stop display-manager.service 并 systemctl mask --runtime display-manager.service（只写 /run，重启后自动恢复）；停用前后记录状态，实验结束后 unmask --runtime 并回读。本阶段不做图形场景；RPi4 上的开机时间只用于比较内核自身的变化，不含窗口管理器启动。

授权说明（2026-11-02）：冷启动（断电上电）由用户手动操作；用户手边有读卡器，可作为内核替换失败时的取卡恢复手段。

boot分区的启动参数（cmdline）仍不在常规授权内。开机时间的串口采集由用户在内网机器上执行，不属于本仓库的板上操作。不用sudo，不碰其他任务的进程。

## 一次性授权：任务5c板上perf实测（2026-10-30，PM裁决）

- 本次允许将板上临时可执行目录从/tmp改为一个可写、且没有noexec的非根文件系统数据分区下新建的专用目录`lko_task5c`；仅用于本次perf实测，用完删除。这是宿主工作区规则的板上路径例外，不作为后续任务的永久授权。
- 写入前只读读取/proc/mounts，列出所有rw且不带noexec的挂载点；选择空间足够的数据分区，记录df及父目录所有者，确认专用目录原先不存在。若没有合适挂载点则停止，不采用其他执行手段。
- 只推任务5b已取得的perf可执行文件和板上确实缺少的依赖库，LD_LIBRARY_PATH只指向专用目录；以root执行version、1秒硬件事件stat、2秒cycles record与evlist、2秒branch record，不改perf_event_paranoid。
- 不remount，不写根文件系统，不安装RPM，不改服务、sysctl/sysfs或安全策略；继续遵守三项身份断言、前后进程/uptime记录及50MB临时产出上限。
- 结束后只删除本次新建的整个lko_task5c目录，用ls确认不存在并记录df前后对照。证据仅上传小体积文本；09、RULES、STATUS与evidence/task5c同commit普通推送GitHub main。


## PM裁决：任务5b续（2026-10-30，覆盖下一节来源/下载的旧条件）

- 接受QB1211696的BUILD_PKG_LIST中`platform/kernel/linux-rpi@0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`为源码来源证明，不再要求包级分支名。PROJECT_BRANCH为项目级字段，USE_BRANCH_POLICY=false；产物目录与板上BUILD_ID一致。QB开始时间按UTC理解，明确标为推断，以此核对内核编译时间位于构建时间窗内。
- 不再登录QB。仅从`http://download.tizen.org/RBS/TIZEN/Tizen/Tizen-Unified-Toolchain/tizen-unified-toolchain_20261028.105834/`目录结构定位两个armv7l RPM，记录URL、大小、SHA-256。公开目录不可访问或缺少指定包时停止，不改用其他来源。
- 追加只读`git branch -r --contains 0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`佐证；其余配置比较、板上perf一次性授权及BPF只读规则继续适用。

## 一次性授权：任务5b（2026-10-30，PM指令）

- 本次允许将`~/Downloads/10_design_v1.md`移动到`$WS/docs/10_design_v1.md`，Downloads不留副本；这是指定源文件的明确例外，其他宿主产出仍仅在WS。
- QB1211696由用户在有界面浏览器内登录；用户数据、下载、缓存仅在`$WS/temp/task5b/browser/`。代理不读取/记录密码、Cookie或token，不在终端索要凭据；登录最多等10分钟。相关页面文本和URL先脱敏，结束关闭浏览器并删除整个会话目录后再继续。
- QB页面SHA必须为`0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`，分支为`sandbox/lhmax2025/kernel_optimization`，构建时间需对应板上版本；不一致即停止。页面找不到所需信息/产物时截图只留temp并停止，不猜测。
- **仅本任务一次允许**：从该QB构建的perf RPM提取perf可执行文件，连同其依赖且板上确实缺少的库，仅推到`/tmp/lko_task5b/`运行；以后需要时另行确认。RPM不安装，不向根文件系统写入，不推无关程序。`LD_LIBRARY_PATH`只指向该目录，所需root仅通过sdb root on取得，不改perf_event_paranoid。
- 本次板上临时目录改为`/tmp/lko_task5b/`，仍须三项身份断言、前后uptime/进程记录、单次产出50MB上限、只读采集以及结束删除并验证。仅执行PM列出的perf version、1秒stat、2秒cycles record+evlist、2秒branch record；不重启、不改sysctl/sysfs、不启动服务或手动加载BPF。
- RPM与截图只留`$WS/temp/task5b/`；evidence/task5b仅上传小于1MB的文本。配置比较使用LLVM GBS buildroot的平台Python和scripts/diffconfig；出现差异逐项说明，不自行判定可接受。

## 板上操作：任务5（2026-10-29，PM授权）

本轮仅通过`sdb connect 192.168.108.26`访问RPi4，不用SSH。以下板上临时目录授权是宿主工作区规则的明确例外；宿主输出仍全部留在WS。

1. 开始前必须做三项身份断言，任何一项不符就停下：uname -r 包含 rpi4；uname -m 为 armv7l；/etc/os-release 为 Tizen。
2. 严格只读：
   - 不写 /proc/sys、/sys（包括 zram、lru_gen、tracing、cpufreq 等）；
   - 不改 resourced、systemd、zram、swap；
   - 不 remount，不在根文件系统 / 下写任何东西，不安装 rpm；
   - 不重启，也不触发会导致重启的操作（板子重启后需要用户手动配置网络）。
3. 临时文件只能放 /tmp/lko_task5/，结束时删除。板上磁盘空间有限，单次产出超过 50 MB 先停下报告。不往板上推可执行文件，只用板上已有的命令。
4. 采集结果用 sdb pull 拉回 $WS/temp/task5/，原始输出留在本地；上传到 evidence/task5/ 的只能是小于 1 MB 的文本摘要。
5. 唯一允许的负载是任务5第 G 节列出的、10 秒以内的 perf 命令。其他测量、压力测试一律不做。
6. 需要 root 才能读的项目，先用 sdb root on 尝试。取不到 root 时，该项标“需要 root、未取得”，不要找其他方式绕过。
7. 板子有可能被其他工作线共用。开始时记录 uptime 和当前的进程列表，结束时再记录一次；如果发现有别人正在跑的实验进程，不要碰，在报告里注明。

## PM裁决：任务4（2026-10-28，优先于历史任务限制）

- 授权在lko/base@f240c280上应用经SHA-256核对的ARM_PMUV3补丁，提交说明只删除PM指定的跨项目报告引用句，保持其余正文、Signed-off-by、Change-Id及作者。
- 仅用对应GBS buildroot的平台工具经qemu-arm执行merge_config.sh与make olddefconfig，四组合输出放WS/temp/pmu_config_check；不完整编译、不sudo、不改宿主工具链。
- 四配置相对任务2必须仅新增ARM_PMUV3=y；任何其他差异或无法在无sudo条件下核对时停止，不推Gerrit。
- 经ls-remote确认授权sandbox不存在才普通推送；已存在或推送拒绝均停下，记录原始错误，不改用其他方式。推后核对远端SHA等于lko/base。

## PM裁决：任务2续六（2026-10-28）

- 允许代理运行脚本的`--audit-only <trace路径> <摘要输出路径>`离线入口，读取已有trace或WS/temp/audit_fixtures/内的文本用例，输出只放WS/temp；正式构建与离线审计必须共用同一份trace_audit函数，不另写判定器。
- 不运行gbs，不执行sudo，不发信号；构建启动仍由用户执行。离线入口必须在构建预检、锁、状态写入及sudo逻辑之前独立退出。
- 归档20:41尝试到temp/attempt_20261027_2041/，不删除或覆盖原始trace/日志。
- 完整trace离线审计及所有负/正对照都符合预期后，才可说明“可以重跑”；任一项不符合则列出Issues停止报告，不自行增加放行路径。
- 保留前轮精确/dev/null字符设备1:3例外及其他外部写入/mkdir拒绝规则。正式export仍要求配置读取与成功mkdir覆盖；离线小片段只要求成功打开覆盖，所有调用的路径、标志、设备及解析失败判定相同。

## PM裁决：任务2续五（优先于后文历史记录）

- 只读核对并修改用户执行脚本；代理不运行脚本、gbs、导出、构建或sudo，只对脚本做bash -n。用户重跑后按任务2续四每10分钟只读监控；异常即停止报告，不自动重试。
- 所有gbs命令（export/build）及后代必须使用：`HOME=$WS/temp/gbs-home GIT_CONFIG_NOSYSTEM=1 GBP_CONF_FILES=$WS/temp/gbs-home/.gbp.conf`。这三个变量不用于成果仓库git commit/push；Git继续使用正常环境的现有GitHub认证。
- `$WS/temp/gbs-home/.gbp.conf`是仅含注释的普通文件；GBP_CONF_FILES非空值完全替换git-buildpackage默认查找列表，不修改系统工具或系统配置。
- 系统运行时白名单新增：`/etc/gnutls/config`（TLS库自身运行时配置）、`/etc/gss/mech.d`（GSSAPI库自身运行时目录）、`/etc/ldap/ldap.conf`（LDAP库自身运行时配置）、`/run/systemd/resolve/stub-resolv.conf`（/etc/resolv.conf指向的实际文件）。
- 以只读、目录方式打开`/tmp`、`/var/tmp`允许；脚本要求O_RDONLY、目录检查通过且不含写入/创建标志，不扩大到目录内文件。
- 除下一条PM明确裁决的/dev/null外，工作区外任何带O_WRONLY、O_RDWR或O_CREAT的成功打开，或任何mkdir/mkdirat调用（包括失败的尝试），都判为失败；脚本同时拒绝O_TRUNC。运行时路径白名单不自动豁免写入标志。发现问题不向进程发信号，等当前命令自然结束再报告。
- PM补充裁决：只对`/dev/null`这一个字符设备放行带写标志的成功打开。必须精确匹配strace -yy返回FD的路径`/dev/null`，且完整设备标注为`<char 1:3>`；不按调用参数里的名字、事后stat或`/dev/*`通配放行。其他工作区外路径（包括/dev下的其他设备）仍一律拒绝带O_WRONLY/O_RDWR/O_CREAT的成功打开。审计摘要单列放行次数、首次原始trace行号并注明“按 PM 裁决放行”；未完成/恢复的调用按起始行计，计数为0时首次行号为none。
- 上次用户运行产物只在WS/temp内整体归档，不删除；保留run_baseline_build.lock原位。新日志不得覆盖历史运行记录。

## PM裁决：任务2续三（优先于后文历史规则）

HOME=$WS/temp/gbs-home、GIT_CONFIG_NOSYSTEM=1 和 GBP_CONF_FILES=$WS/temp/gbs-home/.gbp.conf 这三个环境变量只用于 gbs 命令（export 和 build）以及它派生的进程。本项目结果仓库的 git commit、git push 一律在正常环境下执行，使用本机已有的 GitHub 认证。不修改认证配置，不索要密码。

本轮仅编写由用户在自己的终端运行的构建脚本；代理不运行脚本、导出或构建，只做静态核对与bash -n。脚本仅允许在前台执行一次sudo -v供用户完成必要认证，不执行其他sudo命令、不向进程发送信号；GBS工具自身的sudo调用须如实说明。用户运行结束并告知后再恢复产物核对。

## PM裁决：任务2续二

1. 对"不使用工作目录以外的文件"的界定：
   - 凡是会影响本项目行为的配置、脚本、数据，只能来自工作区。具体包括 gbs.conf、gitconfig、rpm 宏、构建脚本、仓库定义。
   - 系统已安装工具运行所需的程序文件和系统运行时文件（/usr、/lib*、/proc、/sys、/dev，以及 /etc 下的 passwd、nsswitch、ld.so、locale、sudoers 等）不在此限。
2. 在本机上，本项目所有 gbs 命令都必须带下面三个环境变量运行：
   HOME=$WS/temp/gbs-home GIT_CONFIG_NOSYSTEM=1 GBP_CONF_FILES=$WS/temp/gbs-home/.gbp.conf
   不加这三个变量，就不许运行 gbs。
3. 不再采用修改 linux-rpi/.gbs.conf 或 .git/info/exclude 的方案：该文件已被 git 跟踪，保持原样。上一轮报告中列出的"独立工具副本"和"专属隔离环境"两个方案，同样不采用。

本裁决覆盖后文历史任务中的相冲突方案；历史审计保留作证据，不再视为待选择方案。

后面的规则和步骤都服从这两条。

# 项目硬规则

1. 所有临时文件和中间产物只能放在 $WS/temp/（export TMPDIR=$WS/temp），不许写到 $WS 以外的任何地方。
2. GitHub 只用 git push 推到 main，不开 PR，不 force push。只上传必要、重要的文件（文档、补丁、脚本、小体积文本证据）。linux-rpi 源码树、temp/、构建产物、RPM、二进制、大于 1 MB 的文件一律不上传，留在工作目录。
3. 提交署名一律用 Hao Lin <hao.lin@samsung.com>，用 git -c user.name=... -c user.email=... 指定，不改全局配置。
4. linux-rpi 本任务只读：不 checkout 其他分支、不改工作树、不提交。可以把远端分支 fetch 到 refs/remotes 下做只读比对。后续需要改代码时另开分支，届时另行说明。
5. 本项目在 Gerrit 上唯一允许的推送目标是 sandbox/lhmax2025/kernel_optimization，由用户授权。不许推送到其他任何分支或 refs/for/*；不许 force push、删除或改写已推送的提交；以后本项目所有内核改动都只推到这个 sandbox。
   本地分支 lko/base 与该 sandbox 保持一致，作为后续所有实验分支的基线。
6. 控制机器负载：并行度不超过 nproc 的一半。本任务不跑内核编译，也不跑 GBS 构建。
7. 每个任务收尾时更新 $WS/docs/STATUS.md，内容包括：计划、进度、已闭合结论（附证据路径）、需要人工裁决的前提、挂账事项。STATUS.md 与本次产出放在同一个 commit 推送。新 Session 开场先读 STATUS.md 和 RULES.md。
8. 结论必须有证据：给出 文件:行号、commit id 或命令输出。推测要明确标注"推测"。拿不到的信息如实写明原因和尝试过的命令，不要猜。

## 任务2起生效的新增与调整（2026-10-27，PM 指令）

以下规则覆盖上文任务1限定的第4条“源码只读”和第6条“不构建”；其余原规则继续有效。任务2授权在 lko/base 上串行执行 armv7l GCC/LLVM 基线构建，每次 --threads 1、_smp_mflags=-j10，且不超过 nproc 的一半。拆分 a9cc39b8dd1d 时按 PM 明确要求保留原作者 He Fangyu，提交者仍用 Hao Lin <hao.lin@samsung.com>，使用 git -c 指定，不改全局配置。

1. linux-rpi 允许建本地分支，分支名统一用 lko/ 前缀。不许修改 tizen 分支，不许删除或改写任何远端分支；Gerrit推送范围以任务4授权的唯一sandbox为准。
2. PM 需要核对源码时，只上传相关文件，不上传整棵树。路径为 code_snapshots/<内核commit短id>/<源码原路径>，并在 code_snapshots/INDEX.md 中记录：文件、commit、上传原因。单个文件超过 1 MB 时，只上传相关片段，并注明行号范围。
3. 构建产物（RPM、vmlinux、buildroot）全部留在 $WS/temp/，不上传。
4. 分析构建产物（size、readelf、nm、bloat-o-meter、objdump、llvm-bolt 等）时，用 GBS buildroot 里平台自带的工具，不用本机工具链。
5. 构建过程中遇到 sudo 密码或任何凭据要求：立即停止，报告卡在哪一步。不要尝试绕过，也不要索要密码。
6. 优先级：armv7l 优先。aarch64 的优化（包括内核 BOLT）在 armv7l 完成后再做；在此之前，aarch64 只做静态记录，不构建、不上板。
7. 开发板：本任务不碰开发板。今后的板上操作都以 PM 下发的任务为准，执行前必须用三项断言确认板子身份：uname -r 包含 rpi4、uname -m 为 armv7l、os-release 为 Tizen。

任务2停止条件：任一构建失败时，保留日志、分析原因并写入报告，然后停止，不修改 spec 或代码；如果 LLVM 配置实际没有使用 Clang，记录原因并停在编译器核验步骤，等待 PM 决定。收尾仍须更新 STATUS.md，与本次已获得产出同一个 commit 推送 GitHub main。

## 构建进程组管理补充（2026-10-27，PM 后续指令）

本机还有其他编译任务在跑。后续每次构建前后都要检查本次构建的进程组。发现残留时，先等 5 分钟看它是否自行退出；仍未退出就停下报告，不要尝试 sudo，也不要动任何不属于本次构建的进程。

执行时记录本次构建的 PID/PGID、启动时间和命令，启动前确认所用进程组独立且不存在上次未闭合的本任务残留，结束后只核对本次记录的进程组及其身份。等待期间分段进行只读检查，满 5 分钟仍有残留即报告并停止；不通过进程名批量终止，也不清理其他任务的挂载或产物。此前历史记录中的 sudo 清理尝试不构成今后授权。

## 任务2续：配置隔离与越界处置（2026-10-27，PM 指令）

- 不许修改 ~/.gbs.conf、/etc/gbs.conf，也不许修改已安装的 gbs 和 depanneur：本机有其他编译任务在用同一账号。
- 构建中发现有文件写到工作区外时，不要中途向构建进程发信号：中途终止会留下需要 root 才能清理的残留进程。正确做法是：让当前构建自然结束，然后记录写入的路径、时间和进程，停下报告。工作区外的文件不要删除，也不要移动。
- 本轮授权修正lko/base提交标题，审计系统工具的配置加载逻辑和外部配置的section/键名（外部键值不上传），在源码根目录创建被本地exclude忽略的两行普通.gbs.conf，经独立strace导出验证后恢复步骤4–9。审计外部配置仅用于识别并隔离影响，不将它们作为项目配置使用。若项目配置无法被导出读取或存在无法覆盖的外部配置，停在步骤B报告替代方案，不自行选择。
- 每轮构建日志使用build_<gcc|llvm>_r2.log，不覆盖历史日志；构建前后核对本任务进程组，残留先等5分钟，仍存在则报告，不尝试sudo、不操作其他任务进程。外部写入监测仅归属分析，不删除文件，无法确定归属的注明“无法归属”。

## 厂商资料保密规则（2026-11-03起长期生效）

厂商（产品内核 vdlinux）的代码、补丁、提交标题和提交说明属于公司内部资料，只能放在 $WS/vendor_local/ 下（加入 .gitignore），永远不进 linux_kernel_enhancement 仓库、不推 GitHub。凡是包含厂商补丁标题、代码或冲突细节的报告，也只写在 $WS/vendor_local/ 下。推送到 GitHub 的内容只允许出现不含厂商信息的概括（例如“已完成厂商补丁本地入库和试打，详见本地报告”）。不用 sudo。

本条优先于历史代码快照上传及 sandbox 推送授权；涉及上述资料的临时文件、解包文件和试打结果也仅保存在 vendor_local/ 内。

用户 2026-11-03 决定，厂商代码可以推送到公司内部的 Gerrit sandbox（lhmax2025/kernel_optimization），用于出类产品基线镜像；仍然永远不进 GitHub（linux_kernel_enhancement 仓库），报告中含厂商补丁标题、代码、冲突细节的部分仍只写在 $WS/vendor_local/。本任务本身不推 Gerrit，推送另行下达。

## 任务30：一次性 Downloads 例外（2026-12-02，PM授权）

仅本任务允许读取用户指定的 `~/Downloads/lko_pm_20261202_r2.zip`，移动至 `$WS/temp/task30/incoming/`，Downloads 不留副本；不使用旧版输入包。其余工作区文件、保密和凭据规则不变。本轮只做文档备份、离线账本和配置/覆盖度盘点，不连板、不构建、不推Gerrit。评审方写入 `docs/reviews/` 与 `vendor_local/reviews/` 的文件不修改、不提交，后续由PM另行安排审查。

## 任务31：r3输入与离线准备（2026-12-02，PM授权）

仅本任务允许把指定的`~/Downloads/lko_pm_20261202_r3.zip`移动到`$WS/temp/task31/incoming/`。按清单校验旧SHA并归档后替换PM自有记录；评审方目录和文件不修改、不提交。允许基于SR提交建立本地任务分支、在独立临时副本做平台olddefconfig解析；本轮不构建、不连板、不sudo、不推Gerrit。构建与采集脚本仅准备，执行待后续任务。

## 任务31b v2：公开评审与构建方法验证（2026-12-02，PM授权）

本轮只取指定r5包，允许从Downloads移动到temp/task31/incoming_r5；r4不使用。按清单核对旧SHA并归档更新PM记录。公开评审仅在保密检查通过后原文提交；三份内部评审保持原位，不复制、不提交、不推送，只记录路径/大小/SHA。允许追加任务29勘误，不改旧正文。

构建范围限定串行四格：LLVM0完整、LLVM0精简、LLVM0复用环境、GCC0精简；每个新构建根由用户在tmux认证，代理不直接sudo、不处理密码、不发信号。允许固定快照、仅本地最小spec提交及经等价性验证后复用；31c前不构建其他格。空间低于300GiB、快照/版本不符、构建失败或等价性失败时按任务单停止，不自行清理或重跑。不连板、不推Gerrit。

## 任务31b续 v2.1：空间清理与构建方法验证（2026-12-02，PM授权）

只取r6、r7、r9，按各自清单依次核对旧SHA、归档、落地；废弃incoming_r8。公开评审仅增加获准脱敏副本，原文不改；内部配置和解析结果仅保存在vendor_local。任务32 v3等用户提供产品板IP后执行，本轮不连板。

取消新建完整spec参照根，改用任务9 base01并保留其根。构建门槛改为B2至少80GiB、B3至少20GiB、B4至少B2实测根大小加20GiB；固定快照不可访问或工具链版本不符仍停止，不自行换滚动源。

用户已授权删除有明确来源的历史构建根：先列清单、核对使用状态和非构建数据，复制后续所需产物并核对源/副本SHA，再仅在用户已认证的tmux内逐根执行任务单规定的sudo删除命令；每次realpath断言和df留痕。代理不在tmux外sudo、不处理密码、不发信号。任务9 base01、在用、来源不明或含非构建数据的根保留；缓存、仓库、工具链与archive_roots不删。此项覆盖此前禁止清理历史根的限制，但不授权操作其他任务数据。

本轮固定认证会话为`temp/task31b_cont/tmux/t31bc.sock`的`t31bc:0.0`；用户确认认证后，先在该窗格执行`sudo -n true && echo SUDO_OK`，通过才继续。每次发送命令前先发送`C-u`；窗格只用于判断认证和命令结果，不保存或转述内容。如遇疑似敏感输入，立即清除该窗格历史，只报告“发现敏感输入，已清除”。删除命令均在同一窗格执行，不新建窗口。

## 任务31b续2（2026-12-02，PM授权）

只取r10/r11并依次验证旧SHA、归档、落地。固定源按“同一官方快照其他路径→任务9实际已安装包NVR完整覆盖的本地仓库→两者均失败则交PM裁决”顺序选择；不得自行换新快照。构建仍限B2/B3/B4，沿用逐格空间门槛、资源限制和固定tmux认证规则。SUDO_OK未通过立即停止。本轮不再删除任何目录；内部配置与解析结果只在vendor_local。

任务31b续2追加裁决：用户自行临时延长认证时效5小时，仅限本次B部分；代理不修改sudoers。B2/B3/B4每格开始前均在固定窗格先C-u，再检查SUDO_OK，通过后立即启动，失败即停止。B4结束提醒用户删除`/etc/sudoers.d/lko-tmp`。

任务9未保留内核.cmd，不再查找。B2与base01按全部SHF_ALLOC段大小及内容SHA-256、平台nm --size-sort的符号名和大小比较；构建时间、版本字符串、build-id等预期差异单独解释，其他无法解释差异即停止。只有前两项无预期外差异才进入B3；20个C对象及全部汇编对象的.cmd参数改为B2/B3比较，B4仅记录。

任务31b续2 r12（v1.1）裁决覆盖上条的B2停止门槛：B2已判为布局等价，允许B3。B3在同一根以--noinit构建，并匹配base01的LOCALVERSION、构建用户/主机/时间和构建序号；只改标识，不改源码与配置。B3与base01除.BTF、.BTF_ids、.notes外的所有SHF_ALLOC段必须内容一致；BTF不同须核对无序类型集合。B3/B2对比20个C对象及全部汇编对象的.cmd，只有标识差异允许。任一其他段差异则停止，不进入B4。记录pahole版本与实际参数。继续遵守固定窗格C-u、SUDO_OK及不保存/转述窗格内容的规则，本轮不再删除目录。

任务32 v4.1：用户已提供产品板端点（仅内部记录），允许严格只读采集及SR源码引证核对；先身份断言，再按需root on，结束root off并回读。禁止板上文件写入、推送、参数变更、重启、服务操作与信号；不运行会写目录的采集脚本。产品身份、地址、运行数值与明细仅存vendor_local；公开仅记录快照完成概括和SR源码事实。

## 任务33 r13：离线分析与串行构建（PM授权）

只取指定r13包，按预期旧SHA先归档后落地。r13裁决覆盖此前B3字节级比较的停止门槛，允许继续B4和任务单限定的六格，其他格不运行。全部使用任务单的统一构建标识；串行执行，每格可用空间至少40GiB，记录df和墙钟。内部配置、结果及离线数据只在vendor_local/task33；公开仅B4结果与其他格完成计数。

沿用固定t31bc窗格；每条命令前C-u，每格先SUDO_OK，通过才立即启动。失败停止等用户，不在会话外sudo，不处理密码、不保存/转述窗格、不发信号。资源上限CPU400%/内存8GiB、nice10/ionice idle保持；本轮不连板、不推Gerrit、不删除目录。某格构建失败不重试，记录后按任务单继续下一格；同一原因连续失败两格停止。临时sudo设置由用户在全部结束后删除。

任务33 v1.1（用户2026-12-03追加裁决）：撤销RPM Release固定后缀，Release保持原值。仅以KBUILD_BUILD_TIMESTAMP='Tue Dec  1 00:00:00 UTC 2026'、KBUILD_BUILD_USER=lko、KBUILD_BUILD_HOST=lko-build、KBUILD_BUILD_VERSION=1固定标识，沿用B3的spec环境导出方式；不增加内核版本后缀。每格使用与目标提交一致的独立工作树，启动前断言索引预扫描和--commit导出的spec NVR完全一致，不符不启动；实际导出后再次核对。保留此前失败尝试。顺序、逐格SUDO_OK、串行/资源/保密/停止规则不变。
