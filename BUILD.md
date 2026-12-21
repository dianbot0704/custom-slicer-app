# Build and Package AksaratorApp

AksaratorApp is a custom 3D Slicer application. This guide covers Linux and native 64-bit Windows builds. Do not build
the Windows application through WSL.

## Linux quick start

Start in the repository root with the [prerequisites](#prerequisites) installed. CMake should find Qt automatically.
You also need access to the [intraoperative planner repository](#fetch-the-intraoperative-planner-extension).

Choose **one** command to clone the extension's `develop` branch:

**SSH** (default):

```bash
uv run build.py ext-clone --protocol ssh --branch develop
```

**HTTPS**:

```bash
uv run build.py ext-clone --protocol https --branch develop
```

Then build and launch AksaratorApp in Release mode:

```bash
uv run build.py configure --build-type Release
uv run build.py build --parallel 8
./build/Slicer-build/AksaratorApp
```

The first build can take several hours and use tens of gigabytes of disk space. We recommend eight parallel jobs.
Reduce `--parallel` if memory is limited. If CMake cannot find Qt, see [Build on Linux](#build-on-linux).

### Subsequent builds

After the first full build, use `--inner` when only the application, its modules, or the extension have changed:

```bash
uv run build.py build --inner --parallel 8
./build/Slicer-build/AksaratorApp
```

For [Python and UI development](#fast-python-module-development-loop), start the development launcher:

```bash
./scripts/run-aksarator-dev.sh
```

## Background

The initial source files were created using
[KitwareMedical/SlicerCustomAppTemplate](https://github.com/KitwareMedical/SlicerCustomAppTemplate). The
[3D Slicer Developer Guide](https://slicer.readthedocs.io/en/latest/developer_guide/index.html) provides additional
background on Slicer builds.

> **Validated Windows configuration:** The native x64 Release build, NSIS packaging, application startup, SlicerIGT
> module loading, and AimPosition runtime loading have been validated. Connecting to a physical Aim camera still
> requires a connected and correctly configured device.

## Prerequisites

All platforms require:

- Git
- CMake
- A C++ compiler toolchain
- Qt 5.15.2
- [uv](https://docs.astral.sh/uv/), the preferred way to run `build.py` and to install Python command-line tools

This guide runs the build helper as `uv run build.py`, which works the same way in Bash and PowerShell. `build.py` uses
only the Python standard library, so uv runs it with an existing Python installation or downloads a managed one when
none is available. You do not need to install Python yourself, create a virtual environment, or match Slicer's embedded
Python 3.12. If uv is unavailable, any Python 3 interpreter can run the helper directly, for example
`python3 build.py ...`, but uv is the supported default.

A complete Slicer SuperBuild can take several hours and consume tens of gigabytes.

### Linux

Install the required compiler and Qt development packages. If CMake cannot find Qt automatically, specify the Qt
installation directory as shown in [Build on Linux](#build-on-linux).

### Windows

Install:

- Visual Studio Build Tools 2022 with the **Desktop development with C++** workload; the full Visual Studio IDE is
  not required
- Git for Windows
- uv, used to run `build.py` and to install `aqtinstall` as an isolated command-line tool:
  `winget install --exact --id astral-sh.uv`
- Qt 5.15.2 `msvc2019_64`; install it with `aqtinstall` as described below
- Npcap, required by AimPosition to provide `wpcap.dll`
- NSIS, only when producing a Windows installer

#### Use a short build directory outside the repository

On Windows, build in `C:\b\AksaratorApp` rather than in the default `build` directory inside the repository. All
Windows examples in this guide use that path.

The Slicer SuperBuild creates deeply nested paths: external projects, Qt autogen output, Python `site-packages`, and
Nuitka build folders. Most Windows build tools fail on paths longer than 260 characters. A repository cloned under a
user profile, such as `C:\Users\<user>\src\aig\AksaratorApp\build`, adds about 30 characters to every one of those
paths, and the failure can appear hours into the build. `build.py` also moves MSBuild `_autogen` intermediates to
`<build-dir>\msbuild-int`, but that covers only those projects. It does not replace a short build directory.

Because this is not the default location, pass `--build-dir C:\b\AksaratorApp` before the command on every `build.py`
`configure`, `build`, and `ext-build` invocation. Without it, `build.py` uses `build` inside the repository.

Enabling Windows long path support is optional and does not remove the need for a short build directory. The setting
applies only to programs that declare long path support. The MSVC compiler and linker, the Qt 5.15 code generators, and
some third-party build steps do not reliably support long paths. To enable it anyway as a safety net, run this in an
elevated PowerShell session and then open a new shell:

```powershell
New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" `
  -Name LongPathsEnabled -Value 1 -PropertyType DWORD -Force
git config --global core.longpaths true
```

#### Install MSVC Build Tools

Install **Visual Studio Build Tools 2022**, not a Visual Studio IDE edition. This WinGet command installs the C++ build
tools workload and its recommended components, including MSVC v143, a Windows SDK, MSBuild, and CMake:

```powershell
winget install --exact --id Microsoft.VisualStudio.2022.BuildTools `
  --source winget `
  --override "--wait --passive --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended" `
  --accept-package-agreements `
  --accept-source-agreements
```

If Build Tools is already installed, open **Visual Studio Installer**, select **Build Tools 2022**, choose **Modify**,
and enable the **Desktop development with C++** workload with its recommended components.

#### Configure the PowerShell developer environment

Add an `Import-VsDevEnv` function to the PowerShell profile so a normal PowerShell session can load the x64 compiler
environment. Create the profile if needed, then open it in Notepad:

```powershell
$ProfileDirectory = Split-Path -Parent $PROFILE
New-Item -ItemType Directory -Force -Path $ProfileDirectory | Out-Null
if (-not (Test-Path $PROFILE)) {
  New-Item -ItemType File -Path $PROFILE | Out-Null
}
notepad.exe $PROFILE
```

Add this function without removing any existing profile content:

```powershell
function Import-VsDevEnv {
  [CmdletBinding()]
  param()

  $VsWhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
  if (-not (Test-Path $VsWhere)) {
    throw "vswhere.exe was not found. Install Visual Studio Build Tools 2022."
  }

  $VsInstallPath = & $VsWhere `
    -latest `
    -products Microsoft.VisualStudio.Product.BuildTools `
    -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
    -property installationPath
  if (-not $VsInstallPath) {
    throw "Visual Studio Build Tools 2022 with the C++ tools was not found."
  }

  $DevShellModule = Join-Path $VsInstallPath "Common7\Tools\Microsoft.VisualStudio.DevShell.dll"
  Import-Module $DevShellModule
  Enter-VsDevShell `
    -VsInstallPath $VsInstallPath `
    -SkipAutomaticLocation `
    -Arch amd64 `
    -HostArch amd64
}
```

Save the profile, open a new PowerShell session, and verify the environment:

```powershell
Import-VsDevEnv
cl
cmake --version
msbuild -version
```

#### Install Qt with `aqtinstall`

Install the validated `aqtinstall` version as a uv tool. This keeps it isolated from the project and system Python
environments:

```powershell
uv tool install "aqtinstall==3.3.0"
uv tool update-shell
```

Open a new PowerShell session if `aqt` is not immediately available, then verify the tool:

```powershell
aqt version
```

Install the 64-bit MSVC 2019 Qt 5.15.2 kit into `C:\Qt`:

```powershell
aqt install-qt windows desktop 5.15.2 win64_msvc2019_64 -O C:\Qt
```

The resulting kit is `C:\Qt\5.15.2\msvc2019_64`. Verify its version and CMake package:

```powershell
& "C:\Qt\5.15.2\msvc2019_64\bin\qmake.exe" -query QT_VERSION
Test-Path "C:\Qt\5.15.2\msvc2019_64\lib\cmake\Qt5"
```

The commands should print `5.15.2` and `True`. This installation does not include Qt WebEngine, so use the
`--no-webengine` configure option shown below.

## Check out the source

```bash
git clone https://github.com/AIG/AIGSlicer.git
cd <repo-directory>
```

The `aigcamera` source is stored under `Python/aigcamera` and is installed into Slicer's embedded Python by the
`python-aigcamera` SuperBuild target.

## Fetch the intraoperative planner extension

The application expects the separate intraoperative planner repository at `Extensions/intraop-plan-extension`. Clone
or prepare it before the first configure:

```bash
uv run build.py ext-clone
```

For a new clone, choose the protocol that matches your GitHub authentication setup:

- `--protocol ssh` (default) uses `git@github.com:dianbot0704/intraop-plan-extension.git` with your SSH key.
- `--protocol https` uses `https://github.com/dianbot0704/intraop-plan-extension.git` with your Git credentials.

Without `--branch`, a new clone uses the remote's default branch. An existing clone keeps its current branch and
uses its configured `origin` URL for either protocol. To fetch and check out a specific branch:

```bash
uv run build.py ext-clone --branch <branch-name>
```

Run these commands from the repository root; they work unchanged in PowerShell.

## Build on Linux

Follow the [Linux quick start](#linux-quick-start) for a standard installation. If CMake cannot find Qt automatically,
use `--cmake-prefix-path` to specify the Qt installation directory:

```bash
uv run build.py configure \
  --cmake-prefix-path /path/to/Qt5 \
  --build-type Release

uv run build.py build --parallel 8
```

Run the application through its launcher:

```bash
./build/Slicer-build/AksaratorApp
```

By default, the build bundles SlicerIGSIO and SlicerIGT. To disable them for faster iteration or troubleshooting,
reconfigure with:

```bash
cmake -S . -B build \
  -DCMAKE_PREFIX_PATH=/path/to/Qt5 \
  -DCMAKE_BUILD_TYPE=Release \
  -DAksaratorApp_ENABLE_SLICERIGT=OFF
```

## Build on Windows

### Prepare PowerShell

Open a normal PowerShell session, import the Build Tools environment from the profile, change to the repository, and
select the x64 Visual Studio generator:

```powershell
Import-VsDevEnv
cd C:\path\to\AksaratorApp
$env:CMAKE_GENERATOR = "Visual Studio 17 2022"
$env:CMAKE_GENERATOR_PLATFORM = "x64"
```

Confirm that the required tools are available:

```powershell
git --version
cmake --version
cl
uv --version
```

### Prepare the AimPosition runtime

Use the vendor ZIP containing the x64 CPython 3.12 `AimPosition312.pyd` API V3.1.2 binding. Keep the archive outside
version control. The configure command records its location, and the SuperBuild stages `AimPosition312.pyd` and
`libusb0.dll` into the installed `aigcamera` package.

Install Npcap before using the hardware backend. The loader searches the standard
`C:\Windows\System32\Npcap` directory for `wpcap.dll` and its dependencies.

### Configure the SuperBuild

The validated Qt kit does not include Qt WebEngine, so this command disables optional WebEngine support:

```powershell
uv run build.py --build-dir C:\b\AksaratorApp configure `
  --cmake-prefix-path "C:\Qt\5.15.2\msvc2019_64" `
  --aimposition-archive ".\Win_Py3_2026+FileTambahan.zip" `
  --no-system-openssl `
  --no-webengine `
  --build-type Release
```

`--no-system-openssl` lets the SuperBuild provide OpenSSL. Omit `--no-webengine` only when the selected Qt kit
contains the required Qt WebEngine modules.

To intentionally delete an existing build tree and configure it again from scratch, add `--fresh`. Review the deletion
prompt carefully; add `--yes` only when unattended deletion is safe.

### Build and run

Visual Studio is a multi-configuration generator, so select the configuration explicitly:

```powershell
uv run build.py --build-dir C:\b\AksaratorApp build `
  --config Release `
  --parallel 8
```

The SuperBuild builds each external project, and Slicer itself, with a nested `cmake --build` command. `--parallel`
reaches only the outer build, so `build.py` also sets `CMAKE_BUILD_PARALLEL_LEVEL` to the same value. Nested builds read
that variable, and the Visual Studio generator turns it into MSBuild `/m`. Without it, the inner Slicer build compiles
its projects one at a time and uses a single CPU core for its longest step. If the variable is already set in your
environment, `build.py` keeps your value. Use this to give nested builds a lower job count than the outer build:

```powershell
$env:CMAKE_BUILD_PARALLEL_LEVEL = "4"
```

MSBuild builds projects in parallel but compiles the files of each project one at a time. Because VTK has hundreds of
projects, the SuperBuild also compiles each VTK project's files in parallel with MSVC `/MP`
(`AksaratorApp_VTK_MSVC_MP`, `ON` by default). While VTK builds, `--parallel` projects can each run up to one compiler
per logical CPU, so lower `--parallel` if the machine runs short of memory or slows down from swapping. To turn off
`/MP` for VTK, reconfigure with `-DAksaratorApp_VTK_MSVC_MP=OFF` and rebuild.

New Visual Studio builds use `/MP4` for Slicer's own targets in `Slicer-build`. This allows up to four compiler
processes **per project**, independently of the MSBuild project count and VTK's `/MP` setting.

Existing build trees keep their cached settings. To switch one to `/MP4`, reconfigure the SuperBuild and run the
outer build once so it passes the new flags to Slicer. Do not use `--inner` for this first build. MSBuild may
reuse existing object files, so use a clean build to benchmark the change.

```powershell
cmake -S . -B C:\b\AksaratorApp -DCMAKE_CXX_MP_FLAG=ON -DCMAKE_CXX_MP_NUM_PROCESSORS=4
uv run build.py --build-dir C:\b\AksaratorApp build --config Release --parallel 8
```

To reduce memory use, lower `CMAKE_CXX_MP_NUM_PROCESSORS` or disable Slicer's `/MP` with `-DCMAKE_CXX_MP_FLAG=OFF`.
Use `build.py` rather than invoking `cmake --build` directly so nested builds receive both the MSBuild path-length
workaround and the parallel job count.

Launch the application with:

```powershell
C:\b\AksaratorApp\Slicer-build\AksaratorApp.exe
```

Use the launcher rather than the `-real` executable because it configures the required runtime environment.

### Measure the full SuperBuild duration

After configuring, use PowerShell's `Measure-Command` instead of running the build command above:

```powershell
Measure-Command {
  uv run build.py --build-dir C:\b\AksaratorApp build --config Release --parallel 8 2>&1 |
    Tee-Object -FilePath C:\b\AksaratorApp\full-build.log | Out-Host
}
```

PowerShell shows build progress, saves output and errors to `C:\b\AksaratorApp\full-build.log`, and prints the
elapsed time when the build finishes. Each run overwrites the log. The full SuperBuild reuses existing build outputs;
it does not perform a clean build.

## Rebuild individual components

The commands in this section use the default `build` directory. On Windows, pass the build directory before the command
and add `--config Release`. For example:

```powershell
uv run build.py --build-dir C:\b\AksaratorApp build --config Release --target python-aigcamera
uv run build.py --build-dir C:\b\AksaratorApp ext-build --config Release
```

### Rebuild only the application

A SuperBuild `build` reruns the update, patch, and configure steps of every external project before it builds Slicer.
When a dependency's configure step regenerates a header, such as ITK's `vxl_config.h`, that dependency and the Slicer
libraries that include it are recompiled, even if nothing changed in this repository. After the first full build,
use `--inner` while you change only the application, its modules, or the extension. It builds the inner `Slicer-build`
tree directly and skips the external projects:

```bash
uv run build.py build --inner --parallel 8
```

On Windows:

```powershell
uv run build.py --build-dir C:\b\AksaratorApp build --inner --config Release --parallel 8
```

Pass the SuperBuild directory, not `Slicer-build`, as `--build-dir`. The helper then keeps the MSBuild intermediate
directory in the same place as for full builds. Run a full SuperBuild after you pull changes to `CMakeLists.txt`,
`SuperBuild/`, or the pinned dependency revisions.

Rebuild only the embedded `aigcamera` package:

```bash
uv run build.py build --target python-aigcamera
```

Rebuild only the compiled intraoperative planner runtime:

```bash
uv run build.py ext-build
```

If `Python/aigcamera/pyproject.toml` dependencies change, rebuild the dependency targets as needed:

```bash
uv run build.py build --target python-hatchling
uv run build.py build --target python-pillow
```

The SuperBuild installs `opencv-python-headless` through the `python-opencv` target. Its default version is
`4.11.0.86`, selected to remain compatible with the default NumPy 1.26 pin. Rebuild it with:

```bash
uv run build.py build --target python-opencv
```

Verify the installed OpenCV and NumPy versions on Linux:

```bash
build/python-install/bin/PythonSlicer -c "import cv2, numpy; print(cv2.__version__); print(numpy.__version__)"
```

On Windows, run the equivalent command with
`C:\b\AksaratorApp\python-install\bin\PythonSlicer.exe`.

## DICOM receiver on port 104 (DCMTK)

DCMTK's `storescp` refuses any port below 1024 unless it runs as root (a
`geteuid()` check in the tool itself), so `net.ipv4.ip_unprivileged_port_start`
or `setcap` alone do not let the DICOM receiver listen on port 104.
`AksaratorApp_DCMTK_ALLOW_PRIVILEGED_PORTS=ON` (the default) builds DCMTK with
`DISABLE_PORT_PERMISSION_CHECK`, through DCMTK's `CMAKE_PROJECT_DCMTK_INCLUDE`
hook (`SuperBuild/DCMTKDisablePortPermissionCheck.cmake`); the operating system
then decides. On Linux the machine must still allow the port, persistently:

```bash
echo 'net.ipv4.ip_unprivileged_port_start=104' | sudo tee /etc/sysctl.d/60-aksarator-dicom.conf
sudo sysctl --system
```

Windows has no such check. After changing the option, reconfigure the existing build tree and rebuild DCMTK. For
example, to restore DCMTK's root-only check on Linux:

```bash
cmake -S . -B build -DAksaratorApp_DCMTK_ALLOW_PRIVILEGED_PORTS=OFF
uv run build.py build --target DCMTK
```

Developers running stock Slicer (whose DCMTK keeps the check) can instead
redirect port 104 to the receiver's 11112 with the extension's
`tools/dicom_port_redirect.sh`. Do not use both on one machine: with the
redirect installed, connections to 104 go to 11112, not to a receiver on 104.

## Verify compiled Python modules

When `AksaratorApp_ENABLE_COMPILED_FIDUCIAL_DETECTOR` is `ON` (the default), the build compiles both `aigcamera` and
the intraoperative planner runtime with Nuitka.

On Linux, verify the embedded `aigcamera` package with:

```bash
build/python-install/bin/PythonSlicer -c "import aigcamera, aigcamera.backend.aim as aim; print(hasattr(aigcamera, '__compiled__')); print(hasattr(aim, '__compiled__'))"
```

On Windows, use:

```powershell
C:\b\AksaratorApp\python-install\bin\PythonSlicer.exe -c "import aigcamera, aigcamera.backend.aim as aim; print(hasattr(aigcamera, '__compiled__')); print(hasattr(aim, '__compiled__'))"
```

Both checks should print `True` twice. Compiled extension suffixes are `.so` on Linux and `.pyd` on Windows.

Verify the staged intraoperative planner through the application launcher:

```bash
./build/Slicer-build/AksaratorApp --no-main-window --disable-cli-modules --python-code "import IntraopPlanner, IntraopPlannerImpl, Core.fiducial_detector as fd; print(IntraopPlanner.__file__); print(hasattr(IntraopPlannerImpl, '__compiled__')); print(hasattr(fd, '__compiled__'))"
```

On Windows, run the equivalent check with:

```powershell
& "C:\b\AksaratorApp\Slicer-build\AksaratorApp.exe" --no-main-window --disable-cli-modules --python-code "import IntraopPlanner, IntraopPlannerImpl, Core.fiducial_detector as fd; print(IntraopPlanner.__file__); print(hasattr(IntraopPlannerImpl, '__compiled__')); print(hasattr(fd, '__compiled__'))"
```

The module path should end with `IntraopPlanner.pyc`, and the final two checks should print `True`.

## Windows camera runtime requirements

The Windows hardware backend uses the vendor's unsigned x64 CPython 3.12 `AimPosition312.pyd` API V3.1.2 binding.
The build validates identifying markers before staging it. Runtime loading also requires:

- `libusb0.dll`, staged from the same vendor archive
- Npcap's `wpcap.dll` and `Packet.dll`
- The Microsoft Visual C++ runtime
- The AimPosition USB driver when connecting over USB

Do not commit proprietary native libraries or vendor ZIP archives.

## Fast Python module development loop

On Linux, use the development launcher instead of rebuilding after each Python or UI edit:

```bash
./scripts/run-aksarator-dev.sh
```

The script starts the application with source module paths, enables Slicer developer mode, and updates
`Modules/AdditionalPaths` when needed. In AksaratorApp, use **Reload** or **Reload & Test** after making changes.

Use the normal build loop when changing C++, CMake, or compiled artifacts.

## Package the application

### Linux

```bash
cmake --build build/Slicer-build --target PACKAGE
```

Add the appropriate configuration option when using a multi-config generator.

### Windows installer

Install NSIS and build the package target from the inner Slicer build directory:

```powershell
uv run build.py --build-dir C:\b\AksaratorApp build `
  --inner `
  --config Release `
  --target PACKAGE
```

The generated installer is written under `C:\b\AksaratorApp\Slicer-build`. It remains unsigned unless code signing is
configured separately.

## Windows troubleshooting

### CMake cannot find Qt5

Check that `--cmake-prefix-path` points to the Qt kit root, such as `C:\Qt\5.15.2\msvc2019_64`. That directory must
contain `lib\cmake\Qt5`.

### `cl` is not recognized

Run `Import-VsDevEnv` in the current PowerShell session. If the function cannot find the toolchain, use Visual Studio
Installer to confirm that **Build Tools 2022** has the **Desktop development with C++** workload and recommended
components installed.

### The extension clone reports an authentication or access error

Confirm that your GitHub account can access `dianbot0704/intraop-plan-extension`. For SSH, check the key registered
with GitHub. For HTTPS, check the GitHub credentials stored by your Git credential helper.

### Configuration uses the wrong generator or architecture

Delete the build directory with `configure --fresh`, set `CMAKE_GENERATOR` and `CMAKE_GENERATOR_PLATFORM` again, and
reconfigure. CMake cannot safely change the generator or architecture in an existing build tree.

### MSBuild reports `MSB3491` or a path longer than 260 characters

Resume the build through `build.py`, which gives CMake-generated `_autogen` projects short, GUID-based intermediate
directories:

```powershell
uv run build.py --build-dir C:\b\AksaratorApp build --config Release --parallel 8
```

Do not delete the completed SuperBuild solely for this error. If it persists, confirm that the build directory is
`C:\b\AksaratorApp` or a similarly short path. Enabling Windows long path support alone does not reliably fix it; see
[Use a short build directory outside the repository](#use-a-short-build-directory-outside-the-repository).

### Nuitka asks to download MinGW

Reconfigure with the current sources and resume through `build.py`. The SuperBuild passes CMake's selected
`WindowsSDKVersion` to Nuitka so it uses the installed MSVC toolchain.

### AimPosition cannot load `wpcap.dll`

Install Npcap and confirm that `C:\Windows\System32\Npcap\wpcap.dll` exists. Run AksaratorApp through its launcher so
that the native DLL search paths are configured correctly.
