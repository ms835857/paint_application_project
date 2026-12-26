# Group 02 Paint / Shape Drawing Application

CS-226L · Fall 2026 · Group 02

## Project report and Windows verification

The [project report](output/pdf/group-02-paint-project-report.pdf) contains the system design, procedure interfaces, 17 test cases, debugger capture instructions, viva preparation, and the AI tool declaration. Run the cases on the Windows PC after building. The report marks the Visual Studio Insiders results and debugger screenshots as pending.

## Build in Visual Studio Insiders

1. In Visual Studio Installer, install **Desktop development with C++** for **Visual Studio 2026 Insiders**, including the **MSVC x64/x86 build tools** (`v145`) and a **Windows SDK**. [Microsoft installation guide](https://learn.microsoft.com/en-us/cpp/overview/acquire-msvc)
2. Download [Kip Irvine's Project64_VS2026.zip](https://github.com/surferkip/asmbook/raw/refs/heads/main/Project64_VS2026.zip). Extract `Irvine64.obj` from the archive's `Project64_VS2026` directory to `C:\Irvine\Irvine64.obj`. The sample archive ships the x64 object. The following step packages it as the `Irvine64.lib` required by this project. The project supplies `Irvine64.inc` with the declarations it uses.
3. Open **x64 Native Tools Command Prompt** for the Insiders installation. Create the library once, or use your course-provided x64 `Irvine64.lib` if it is already installed under `C:\Irvine`.

   ```bat
   lib /nologo /machine:x64 /out:"C:\Irvine\Irvine64.lib" "C:\Irvine\Irvine64.obj"
   ```

4. In Visual Studio Insiders, use **File → Open → Project/Solution** to open `Group02Paint.vcxproj`. Select **Debug** and **x64**. The project already enables MASM, selects `main` as the entry point, and links `Irvine64.lib` plus the Windows SDK's x64 `kernel32.lib`.
5. Press **Ctrl+Shift+B** to build, then **Ctrl+F5** to run. The executable is `x64\Debug\Group02Paint.exe`. Use a console at least **80 columns by 37 rows** so it can show the 32 canvas rows, four HUD rows, and the exit message. If the application reports that the viewport is too small, enlarge the console or reduce its font size, then run the executable again from that console.

From the same developer prompt, you can also build and run from the project directory.

```bat
msbuild Group02Paint.vcxproj /t:Build /p:Configuration=Debug /p:Platform=x64
x64\Debug\Group02Paint.exe
echo %ERRORLEVEL%
```

The project defaults to `C:\Irvine`. To use a different library folder from the prompt, add `/p:Irvine64Dir="D:\path\to\Irvine"` to the MSBuild command. For IDE builds with a different folder, set the `Irvine64Dir` environment variable before starting Visual Studio.

## Controls

| Key | Action |
| --- | --- |
| Arrows or W/A/D | Move the cursor. Use Down Arrow to move down. The pixel and eraser tools also apply their color at the new cell |
| Space | Apply the pixel, eraser, or bucket tool, or set the next point for the active shape |
| 1–8 | Select black, blue, green, cyan, red, magenta, yellow, or white. Selecting a palette color while erasing switches back to the pixel tool |
| P | Select the pixel tool with the current color |
| E | Select the eraser and set the color to black |
| L | Line. Set both endpoints with Space |
| R | Rectangle outline. Set opposite corners with Space |
| F | Filled rectangle. Set opposite corners with Space |
| T | Triangle. Set all three vertices with Space |
| O | Circle. Set its center, then a radius point with Space |
| B | Bucket. Press Space to fill the four-connected region at the cursor |
| C or X | Clear the canvas to black and reset any pending points |
| S | Save the canvas to `drawing.bin` in the working directory |
| K | Load the canvas from `drawing.bin` in the working directory |
| Esc | Restore the console cursor and exit with code 0 |

The `+` marks the cursor. The HUD shows the coordinates, tool, color, palette, and the number of points entered for a shape. Selecting a tool resets pending points. Release Space between points. The circle radius is the larger of the horizontal and vertical distances from the center to the second point.

## Drawing files

`drawing.bin` contains exactly 2,560 color bytes in canvas row order. Saving writes a temporary file in the working directory and replaces the drawing file after a complete write. Loading validates the size and all color values before copying the drawing into the canvas. The HUD reports whether each operation succeeded.

## Canvas memory layout

| Symbol | Storage | Initial value or purpose |
| --- | --- | --- |
| `CANVAS_W`, `CANVAS_H` | Assembly-time constants | `80`, `32` |
| `CanvasBuffer` | 2,560 bytes in `.data?` | One byte per cell for console color indices `0`–`15` |
| `CursorX`, `CursorY` | One `DWORD` each | `0`, `0` |
| `CurrentColor` | `BYTE` | `15` (white) |
| `CurrentTool` | `BYTE` | `0` (freehand pixel tool) |
| `AnchorX`, `AnchorY` | One `DWORD` each | First shape point, initially `0`, `0` |
| `HasAnchor` | `BYTE` | `0` (no anchor set) |
| `Vertex2X/Y`, `Vertex3X/Y` | One `DWORD` per coordinate | Second and third triangle vertices |
| `HasSecondVertex` | `BYTE` | `0` (no second triangle vertex set) |
| `FillStackX`, `FillStackY` | 2,560 `DWORD` entries each | Pending four-connected flood fill coordinates |
| `LoadBuffer` | 2,561 bytes | Stages a load. The extra byte detects oversized files |

The row-major byte offset is `Y * CANVAS_W + X`. The last cell `(79, 31)` is at offset `2559`. `PlotPixel` and `GetPixel` check coordinates before using that formula, and `ClearCanvas` wipes the framebuffer with `REP STOSB`.

## Proposed repository roles

| Group member | Area |
| --- | --- |
| Member 1 | Core canvas and rendering |
| Member 2 | Keyboard input and HUD |
| Member 3 | Bresenham line and triangle |
| Member 4 | Rectangles and midpoint circle |
| Member 5 | Flood fill, file I/O, report and testing |

## Project guide

[Project brief](PRD.md) · [Run locally](docs/RUNBOOK.md) · [Architecture](docs/ARCHITECTURE.md) · [Review status](PROJECT_STATUS.md)

![Read input → Draw a shape → Save the canvas](docs/media/workflow.png)
