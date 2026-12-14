OPTION CASEMAP:NONE

CANVAS_W EQU 80
CANVAS_H EQU 32
CANVAS_BYTES EQU CANVAS_W * CANVAS_H
HUD_ROWS EQU 4
SCREEN_ROWS EQU CANVAS_H + HUD_ROWS

TOOL_PIXEL EQU 0
TOOL_ERASER EQU 1
TOOL_LINE EQU 2
TOOL_RECT EQU 3
TOOL_FILLED_RECT EQU 4
TOOL_TRIANGLE EQU 5
TOOL_CIRCLE EQU 6
TOOL_FILL EQU 7
TOOL_LABEL_SIZE EQU 12
COLOR_WHITE EQU 15
CURSOR_ATTR EQU 1Fh
PALETTE_SIZE EQU 8

STD_INPUT_HANDLE EQU -10
STD_OUTPUT_HANDLE EQU -11
KEY_EVENT EQU 1
VK_ESCAPE EQU 1Bh
VK_SPACE EQU 20h
VK_LEFT EQU 25h
VK_UP EQU 26h
VK_RIGHT EQU 27h
VK_DOWN EQU 28h

; Win32 structure sizes and offsets, in bytes.
INPUT_RECORD_SIZE EQU 20
INPUT_KEY_DOWN EQU 4
INPUT_REPEAT EQU 8
INPUT_VK EQU 10
INPUT_ASCII EQU 14
SCREEN_INFO_SIZE EQU 22
SCREEN_WINDOW_LEFT EQU 10
SCREEN_WINDOW_TOP EQU 12
SCREEN_WINDOW_RIGHT EQU 14
SCREEN_WINDOW_BOTTOM EQU 16
CHAR_INFO_SIZE EQU 4
CHAR_INFO_ATTR EQU 2

GENERIC_READ EQU 80000000h
GENERIC_WRITE EQU 40000000h
FILE_SHARE_READ EQU 1
FILE_SHARE_DELETE EQU 4
OPEN_EXISTING EQU 3
FILE_ATTRIBUTE_NORMAL EQU 80h
FILE_FLAG_WRITE_THROUGH EQU 80000000h
MOVEFILE_REPLACE_EXISTING EQU 1
MAX_PATH EQU 260

; Shared row-major lookup for ECX = X and EDX = Y. Rejects negative coordinates
; through unsigned comparisons and returns the byte offset in EAX.
mCanvasOffset MACRO outsideLabel
    cmp ecx, CANVAS_W
    jae outsideLabel
    cmp edx, CANVAS_H
    jae outsideLabel
    imul eax, edx, CANVAS_W
    add eax, ecx
ENDM

; Plot through the common bounds checks and row-major calculation.
mPlotPixel MACRO xValue, yValue
    mov ecx, xValue
    mov edx, yValue
    movzx r8d, CurrentColor
    call PlotPixel
ENDM

; Swap two 64-bit registers without a temporary general-purpose register.
mSwapInt MACRO first, second
    push first
    mov first, second
    pop second
ENDM

; Draw one symmetry point using the center and signed offsets.
mCirclePoint MACRO xOperation, xOffset, yOperation, yOffset
    mov r10d, r12d
    xOperation r10d, xOffset
    mov r11d, r13d
    yOperation r11d, yOffset
    mPlotPixel r10d, r11d
ENDM

.data
    CursorX      DWORD 0
    CursorY      DWORD 0
    CurrentColor BYTE  COLOR_WHITE
    CurrentTool  BYTE  TOOL_PIXEL
    HasAnchor    BYTE  0
    HasSecondVertex BYTE 0
    SpaceDown    BYTE  0
    SaveDown     BYTE  0
    LoadDown     BYTE  0
    ; Three consecutive (X, Y) pairs for DrawTriangle.
    AnchorX      DWORD 0
    AnchorY      DWORD 0
    Vertex2X     DWORD 0
    Vertex2Y     DWORD 0
    Vertex3X     DWORD 0
    Vertex3Y     DWORD 0

    Palette      BYTE  0, 9, 10, 11, 12, 13, 14, 15

    HudStatus    BYTE "X="
    HudX         BYTE "00  Y="
    HudY         BYTE "00  Tool: "
    HudTool      BYTE "Pixel       "
                 BYTE "  Points: "
    HudPoints    BYTE "-/-"
                 BYTE "  Color: "
    HudColor     BYTE "00  Palette  "
    HudSwatches  BYTE "1 2 3 4 5 6 7 8", 0
    HUD_PALETTE_COLUMN EQU HudSwatches - HudStatus

    ToolLabels   BYTE "Pixel       ", "Eraser      ", "Line        ", "Rectangle   "
                 BYTE "Filled rect ", "Triangle    ", "Circle      ", "Bucket      "
    ToolPoints   BYTE 0, 0, 2, 2, 2, 3, 2, 0
    HudMove      BYTE "Arrows / WAD  Move    Space  Apply / Set point    P  Pixel    E  Eraser", 0
    HudShapes    BYTE "L Line   R Rectangle   F Filled rect   T Triangle   O Circle   B Bucket", 0
    HudKeys      BYTE "1-8 Color  C/X Clear  S Save  K Load  Esc Exit  "
    HudFileStatus BYTE 32 DUP(0)
    FileName     BYTE "drawing.bin", 0
    TempFolder   BYTE ".", 0
    TempPrefix   BYTE "pnt", 0
    SaveOK       BYTE "Saved drawing.bin", 0
    SaveError    BYTE "Could not save drawing.bin", 0
    LoadOK       BYTE "Loaded drawing.bin", 0
    LoadError    BYTE "Could not load drawing.bin", 0
    ExitMessage  BYTE "Group 02 Paint closed.", 13, 10, 0
    SetupMessage BYTE "Group 02 Paint needs a Windows console at least 80 x 37 cells.", 13, 10, 0
    ErrorMessage BYTE "Group 02 Paint stopped after a console error.", 13, 10, 0

.data?
    ; One color byte per cell. Row Y, column X is at Y * CANVAS_W + X.
    CanvasBuffer     BYTE CANVAS_BYTES DUP(?)
    ScreenRow        BYTE (CANVAS_W * CHAR_INFO_SIZE) DUP(?)
    FillStackX       DWORD CANVAS_BYTES DUP(?)
    FillStackY       DWORD CANVAS_BYTES DUP(?)
    LoadBuffer       BYTE (CANVAS_BYTES + 1) DUP(?)
    TempFileName     BYTE MAX_PATH DUP(?)

    ConsoleIn        QWORD ?
    ConsoleOut       QWORD ?
    WindowLeft       WORD  ?
    WindowTop        WORD  ?
    ScreenInfo       BYTE  SCREEN_INFO_SIZE DUP(?)
    SavedCursorInfo  DWORD 2 DUP(?)
    HiddenCursorInfo DWORD 2 DUP(?)
    KeyRecord        BYTE  INPUT_RECORD_SIZE DUP(?)
    KeyRecordsRead   DWORD ?
    KeyRepeats       WORD  ?

.code
INCLUDE Irvine64.inc
EXTERN GetStdHandle:PROC
EXTERN GetConsoleMode:PROC
EXTERN GetConsoleScreenBufferInfo:PROC
EXTERN GetConsoleCursorInfo:PROC
EXTERN SetConsoleCursorInfo:PROC
EXTERN SetConsoleCursorPosition:PROC
EXTERN WriteConsoleOutputA:PROC
EXTERN ReadConsoleInputA:PROC
EXTERN CreateFileA:PROC
EXTERN ReadFile:PROC
EXTERN WriteFile:PROC
EXTERN CloseHandle:PROC
EXTERN GetTempFileNameA:PROC
EXTERN MoveFileExA:PROC
EXTERN DeleteFileA:PROC
PUBLIC main

; -----------------------------------------------------------------------------
; main
; Receives: No arguments. Windows invokes this process entry point.
; Returns: Does not return. ExitProcess receives 0 on Esc or 1 on console error.
; Registers Used: RAX, RCX, RDX, R8, RSP and general-purpose volatile registers
;                 used by callees.
; Affected: RSP is adjusted. Calls may change RAX, RCX, RDX, R8-R11 and flags.
; -----------------------------------------------------------------------------
main PROC FRAME
    sub rsp, 38h
    .allocstack 38h
    .endprolog

    call InitConsole
    test eax, eax
    jz SetupFailed

    call ClearCanvas
Refresh:
    call RenderScreen
    test eax, eax
    jz ConsoleFailed

WaitForKey:
    call ReadKeyInput
    test eax, eax
    jz ConsoleFailed

    cmp eax, VK_ESCAPE
    je ExitNormally
    cmp eax, VK_SPACE
    je ApplyTool
    cmp eax, 'S'
    je SaveDrawing
    cmp eax, 'K'
    je LoadDrawing

    cmp eax, '1'
    jb CheckCommands
    cmp eax, '8'
    ja CheckCommands
    sub eax, '1'
    lea rdx, Palette
    mov al, BYTE PTR [rdx + rax]
    mov CurrentColor, al
    cmp CurrentTool, TOOL_ERASER
    jne Refresh
    mov CurrentTool, TOOL_PIXEL
    jmp Refresh

CheckCommands:
    cmp eax, 'P'
    je ChoosePixel
    cmp eax, 'E'
    je ChooseEraser
    cmp eax, 'L'
    je ChooseLine
    cmp eax, 'R'
    je ChooseRectangle
    cmp eax, 'F'
    je ChooseFilledRectangle
    cmp eax, 'T'
    je ChooseTriangle
    cmp eax, 'O'
    je ChooseCircle
    cmp eax, 'B'
    je ChooseBucket
    cmp eax, 'C'
    je WipeCanvas
    cmp eax, 'X'
    je WipeCanvas

    cmp eax, VK_UP
    je MoveUp
    cmp eax, 'W'
    je MoveUp
    cmp eax, VK_DOWN
    je MoveDown
    cmp eax, VK_LEFT
    je MoveLeft
    cmp eax, 'A'
    je MoveLeft
    cmp eax, VK_RIGHT
    je MoveRight
    cmp eax, 'D'
    jne WaitForKey

MoveRight:
    cmp CursorX, CANVAS_W - 1
    jae WaitForKey
    inc CursorX
    jmp CursorMoved
MoveLeft:
    cmp CursorX, 0
    je WaitForKey
    dec CursorX
    jmp CursorMoved
MoveUp:
    cmp CursorY, 0
    je WaitForKey
    dec CursorY
    jmp CursorMoved
MoveDown:
    cmp CursorY, CANVAS_H - 1
    jae WaitForKey
    inc CursorY

CursorMoved:
    cmp CurrentTool, TOOL_ERASER
    ja Refresh
PaintAtCursor:
    mPlotPixel CursorX, CursorY
    jmp Refresh

ApplyTool:
    cmp CurrentTool, TOOL_ERASER
    jbe PaintAtCursor
    cmp CurrentTool, TOOL_FILL
    je FillAtCursor
    call HandleShapePoint
    jmp Refresh
FillAtCursor:
    mov ecx, CursorX
    mov edx, CursorY
    call FloodFill
    jmp Refresh

ChoosePixel:
    mov eax, TOOL_PIXEL
    jmp SetTool
ChooseEraser:
    mov CurrentColor, 0
    mov eax, TOOL_ERASER
    jmp SetTool
ChooseLine:
    mov eax, TOOL_LINE
    jmp SetTool
ChooseRectangle:
    mov eax, TOOL_RECT
    jmp SetTool
ChooseFilledRectangle:
    mov eax, TOOL_FILLED_RECT
    jmp SetTool
ChooseTriangle:
    mov eax, TOOL_TRIANGLE
    jmp SetTool
ChooseCircle:
    mov eax, TOOL_CIRCLE
    jmp SetTool
ChooseBucket:
    mov eax, TOOL_FILL
SetTool:
    mov CurrentTool, al
    mov HasAnchor, 0
    mov HasSecondVertex, 0
    jmp Refresh

SaveDrawing:
    call SaveCanvasToFile
    lea rcx, SaveError
    test eax, eax
    jz ShowFileStatus
    lea rcx, SaveOK
    jmp ShowFileStatus

LoadDrawing:
    call LoadCanvasFromFile
    lea rcx, LoadError
    test eax, eax
    jz ShowFileStatus
    mov HasAnchor, 0
    mov HasSecondVertex, 0
    lea rcx, LoadOK

ShowFileStatus:
    lea rdx, HudFileStatus
CopyFileStatus:
    mov al, BYTE PTR [rcx]
    mov BYTE PTR [rdx], al
    inc rcx
    inc rdx
    test al, al
    jnz CopyFileStatus
    jmp Refresh
WipeCanvas:
    call ClearCanvas
    mov HasAnchor, 0
    mov HasSecondVertex, 0
    jmp Refresh

ExitNormally:
    mov DWORD PTR [rsp + 20h], 0
    lea rax, ExitMessage
    jmp RestoreConsole
ConsoleFailed:
    mov DWORD PTR [rsp + 20h], 1
    lea rax, ErrorMessage
RestoreConsole:
    mov QWORD PTR [rsp + 28h], rax
    mov rcx, ConsoleOut
    lea rdx, SavedCursorInfo
    call SetConsoleCursorInfo

    ; Place the normal console cursor below the application before writing.
    movzx edx, WindowTop
    add edx, SCREEN_ROWS
    shl edx, 16
    mov dx, WindowLeft
    mov rcx, ConsoleOut
    call SetConsoleCursorPosition

    mov rdx, QWORD PTR [rsp + 28h]
    call WriteString
    mov ecx, DWORD PTR [rsp + 20h]
    call ExitProcess

SetupFailed:
    lea rdx, SetupMessage
    call WriteString
    mov ecx, 1
    call ExitProcess
main ENDP

; -----------------------------------------------------------------------------
; InitConsole
; Receives: Standard input and output handles from the Windows process.
; Returns: EAX nonzero on success. Saves the viewport origin and cursor settings,
;          then hides the hardware cursor. EAX = 0 on failure.
; Registers Used: RAX, RCX, RDX, R8, RSP and volatile registers used by Win32.
; Affected: RAX, RCX, RDX, R8-R11 and flags may change. Restores RSP.
; -----------------------------------------------------------------------------
InitConsole PROC FRAME
    sub rsp, 28h
    .allocstack 28h
    .endprolog

    mov ecx, STD_INPUT_HANDLE
    call GetStdHandle
    mov ConsoleIn, rax
    mov rcx, rax
    lea rdx, [rsp + 20h]
    call GetConsoleMode
    test eax, eax
    jz InitFailed

    mov ecx, STD_OUTPUT_HANDLE
    call GetStdHandle
    mov ConsoleOut, rax
    mov rcx, rax
    lea rdx, ScreenInfo
    call GetConsoleScreenBufferInfo
    test eax, eax
    jz InitFailed

    movzx eax, WORD PTR [ScreenInfo + SCREEN_WINDOW_LEFT]
    mov WindowLeft, ax
    movzx edx, WORD PTR [ScreenInfo + SCREEN_WINDOW_RIGHT]
    sub edx, eax
    cmp edx, CANVAS_W - 1
    jl InitFailed

    movzx eax, WORD PTR [ScreenInfo + SCREEN_WINDOW_TOP]
    mov WindowTop, ax
    movzx edx, WORD PTR [ScreenInfo + SCREEN_WINDOW_BOTTOM]
    sub edx, eax
    cmp edx, SCREEN_ROWS           ; Last visible row is reserved for exit text
    jl InitFailed

    mov rcx, ConsoleOut
    lea rdx, SavedCursorInfo
    call GetConsoleCursorInfo
    test eax, eax
    jz InitFailed

    mov eax, DWORD PTR [SavedCursorInfo]
    mov DWORD PTR [HiddenCursorInfo], eax
    mov DWORD PTR [HiddenCursorInfo + 4], 0
    mov rcx, ConsoleOut
    lea rdx, HiddenCursorInfo
    call SetConsoleCursorInfo
    jmp InitDone
InitFailed:
    xor eax, eax
InitDone:
    add rsp, 28h
    ret
InitConsole ENDP

; -----------------------------------------------------------------------------
; ClearCanvas
; Receives: The address and dimensions of the global CanvasBuffer.
; Returns: Every canvas byte set to 0 (black).
; Registers Used: RAX, RCX, RDI and RSP.
; Affected: AL, RCX and direction flag (cleared). Restores RDI and RSP.
; -----------------------------------------------------------------------------
ClearCanvas PROC FRAME
    push rdi
    .pushreg rdi
    .endprolog

    lea rdi, CanvasBuffer
    mov ecx, CANVAS_BYTES
    cld
    mov al, 0
    rep stosb

    pop rdi
    ret
ClearCanvas ENDP

; -----------------------------------------------------------------------------
; PlotPixel
; Receives: ECX = X, EDX = Y, R8B = color index 0-15.
; Returns: EAX = 1 after writing a valid pixel. EAX = 0 for invalid inputs.
; Registers Used: RAX, RCX, RDX, R8, R9.
; Affected: RAX, R9 and arithmetic flags.
; -----------------------------------------------------------------------------
PlotPixel PROC
    mCanvasOffset PlotRejected
    cmp r8b, COLOR_WHITE
    ja PlotRejected
    lea r9, CanvasBuffer
    mov BYTE PTR [r9 + rax], r8b
    mov eax, 1
    ret
PlotRejected:
    xor eax, eax
    ret
PlotPixel ENDP

; -----------------------------------------------------------------------------
; GetPixel
; Receives: ECX = X, EDX = Y.
; Returns: AL = stored color index. AL = 0 for coordinates outside the canvas.
; Registers Used: RAX, RCX, RDX, R8.
; Affected: RAX, R8 and arithmetic flags.
; -----------------------------------------------------------------------------
GetPixel PROC
    mCanvasOffset ReadOutside
    lea r8, CanvasBuffer
    movzx eax, BYTE PTR [r8 + rax]
    ret
ReadOutside:
    xor eax, eax
    ret
GetPixel ENDP

; -----------------------------------------------------------------------------
; HandleShapePoint
; Receives: CurrentTool, CursorX/Y, CurrentColor and the pending vertex flags.
; Returns: Stores the next vertex or draws the shape and clears the flags.
; Registers Used: RAX, RCX, RDX, R8, R9, RSP and volatile registers of callees.
; Affected: RAX, RCX, RDX, R8-R11, flags, vertex state and possibly CanvasBuffer.
;           Restores RSP.
; -----------------------------------------------------------------------------
HandleShapePoint PROC FRAME
    sub rsp, 28h
    .allocstack 28h
    .endprolog

    mov r8d, CursorX
    mov r9d, CursorY
    cmp HasAnchor, 0
    jne HaveFirstPoint
    mov AnchorX, r8d
    mov AnchorY, r9d
    mov HasAnchor, 1
    jmp PointDone

HaveFirstPoint:
    cmp CurrentTool, TOOL_TRIANGLE
    jne DrawTwoPointShape
    cmp HasSecondVertex, 0
    jne DrawThreePointShape
    mov Vertex2X, r8d
    mov Vertex2Y, r9d
    mov HasSecondVertex, 1
    jmp PointDone

DrawThreePointShape:
    mov Vertex3X, r8d
    mov Vertex3Y, r9d
    lea rcx, AnchorX
    call DrawTriangle
    jmp ShapeFinished

DrawTwoPointShape:
    mov ecx, AnchorX
    mov edx, AnchorY
    cmp CurrentTool, TOOL_LINE
    je ApplyLine
    cmp CurrentTool, TOOL_RECT
    je ApplyRectangle
    cmp CurrentTool, TOOL_FILLED_RECT
    je ApplyFilledRectangle
    call DrawCircle
    jmp ShapeFinished

ApplyLine:
    call DrawLine
    jmp ShapeFinished
ApplyRectangle:
    call DrawRect
    jmp ShapeFinished
ApplyFilledRectangle:
    call DrawFilledRect

ShapeFinished:
    mov HasAnchor, 0
    mov HasSecondVertex, 0
PointDone:
    add rsp, 28h
    ret
HandleShapePoint ENDP

; -----------------------------------------------------------------------------
; DrawLine
; Receives: ECX/EDX = first X/Y, R8D/R9D = last X/Y (both points on canvas).
;           CurrentColor supplies the pixel color.
; Returns: Writes the line to CanvasBuffer, including both endpoints.
; Registers Used: RAX, RBX, RCX, RDX, RSI, RDI, R8-R10, R12-R15, RSP.
; Affected: RAX, RCX, RDX, R8-R10 and arithmetic flags. Restores RBX, RSI, RDI,
;           R12-R15 and RSP.
; -----------------------------------------------------------------------------
DrawLine PROC FRAME
    push rbx
    .pushreg rbx
    push rsi
    .pushreg rsi
    push rdi
    .pushreg rdi
    push r12
    .pushreg r12
    push r13
    .pushreg r13
    push r14
    .pushreg r14
    push r15
    .pushreg r15
    sub rsp, 30h
    .allocstack 30h
    .endprolog

    mov ebx, ecx
    mov esi, edx
    mov r12d, r8d
    mov r13d, r9d

    mov DWORD PTR [rsp + 20h], 1   ; X step
    mov r14d, r12d
    sub r14d, ebx                 ; dx = abs(x2 - x1)
    jns HaveDeltaX
    neg r14d
    mov DWORD PTR [rsp + 20h], -1
HaveDeltaX:
    mov DWORD PTR [rsp + 24h], 1   ; Y step
    mov r15d, r13d
    sub r15d, esi                 ; dy = abs(y2 - y1)
    jns HaveDeltaY
    neg r15d
    mov DWORD PTR [rsp + 24h], -1
HaveDeltaY:
    test r14d, r14d
    jz VerticalLine
    test r15d, r15d
    jz HorizontalLine

    mov edi, r14d
    sub edi, r15d                 ; err = dx - dy
LinePixel:
    mPlotPixel ebx, esi
    cmp ebx, r12d
    jne LineStep
    cmp esi, r13d
    je LineDone

LineStep:
    mov r10d, edi
    shl r10d, 1                   ; e2 = 2 * err, shared by both decisions
    mov eax, r15d
    neg eax
    cmp r10d, eax
    jle CheckYStep
    sub edi, r15d
    add ebx, DWORD PTR [rsp + 20h]
CheckYStep:
    cmp r10d, r14d
    jge LinePixel
    add edi, r14d
    add esi, DWORD PTR [rsp + 24h]
    jmp LinePixel

VerticalLine:
    mPlotPixel ebx, esi
    cmp esi, r13d
    je LineDone
    add esi, DWORD PTR [rsp + 24h]
    jmp VerticalLine

HorizontalLine:
    mPlotPixel ebx, esi
    cmp ebx, r12d
    je LineDone
    add ebx, DWORD PTR [rsp + 20h]
    jmp HorizontalLine

LineDone:
    add rsp, 30h
    pop r15
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret
DrawLine ENDP

; -----------------------------------------------------------------------------
; DrawRect
; Receives: ECX/EDX and R8D/R9D = opposite on-canvas corners. CurrentColor supplies
;           the color. Either corner can come first.
; Returns: Writes the outline using four calls to DrawLine.
; Registers Used: RAX, RBX, RCX, RDX, RSI, R8-R10, R12, R13, RSP.
; Affected: RAX, RCX, RDX, R8-R10 and flags. Restores RBX, RSI, R12, R13 and RSP.
; -----------------------------------------------------------------------------
DrawRect PROC FRAME
    push rbx
    .pushreg rbx
    push rsi
    .pushreg rsi
    push r12
    .pushreg r12
    push r13
    .pushreg r13
    sub rsp, 28h
    .allocstack 28h
    .endprolog

    call NormalizeCorners
    mov ebx, ecx
    mov esi, edx
    mov r12d, r8d
    mov r13d, r9d

    mov r9d, esi                  ; Top edge
    call DrawLine

    mov ecx, r12d                 ; Right edge
    mov edx, esi
    mov r8d, r12d
    mov r9d, r13d
    call DrawLine

    mov ecx, r12d                 ; Bottom edge
    mov edx, r13d
    mov r8d, ebx
    mov r9d, r13d
    call DrawLine

    mov ecx, ebx                  ; Left edge
    mov edx, r13d
    mov r8d, ebx
    mov r9d, esi
    call DrawLine

    add rsp, 28h
    pop r13
    pop r12
    pop rsi
    pop rbx
    ret
DrawRect ENDP

; -----------------------------------------------------------------------------
; DrawFilledRect
; Receives: ECX/EDX and R8D/R9D = opposite on-canvas corners. CurrentColor supplies
;           the color. Either corner can come first.
; Returns: Writes all cells inside the rectangle, including its border.
; Registers Used: RAX, RBX, RCX, RDX, RSI, RDI, R8, R9, R12, R13, RSP.
; Affected: RAX, RCX, RDX, R8, R9 and flags. Restores RBX, RSI, RDI, R12, R13, RSP.
; -----------------------------------------------------------------------------
DrawFilledRect PROC FRAME
    push rbx
    .pushreg rbx
    push rsi
    .pushreg rsi
    push rdi
    .pushreg rdi
    push r12
    .pushreg r12
    push r13
    .pushreg r13
    sub rsp, 20h
    .allocstack 20h
    .endprolog

    call NormalizeCorners
    mov ebx, ecx                  ; Left edge
    mov esi, edx                  ; Current row starts at top edge
    mov r12d, r8d                 ; Right edge
    mov r13d, r9d                 ; Bottom edge
FilledRow:
    mov edi, ebx
FilledCell:
    mPlotPixel edi, esi
    inc edi
    cmp edi, r12d
    jle FilledCell
    inc esi
    cmp esi, r13d
    jle FilledRow

    add rsp, 20h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret
DrawFilledRect ENDP

; -----------------------------------------------------------------------------
; NormalizeCorners
; Receives: ECX/EDX and R8D/R9D = opposite on-canvas corners.
; Returns: ECX/EDX = minimum X/Y, R8D/R9D = maximum X/Y.
; Registers Used: RCX, RDX, R8, R9, RBP and RSP.
; Affected: RCX, RDX, R8, R9 and arithmetic flags. Restores RBP and RSP.
; -----------------------------------------------------------------------------
NormalizeCorners PROC FRAME
    push rbp
    .pushreg rbp
    mov rbp, rsp
    .setframe rbp, 0
    .endprolog

    ; The frame pointer keeps unwind state stable during the temporary pushes.
    cmp ecx, r8d
    jle CornersXSorted
    mSwapInt rcx, r8
CornersXSorted:
    cmp edx, r9d
    jle CornersSorted
    mSwapInt rdx, r9
CornersSorted:
    lea rsp, [rbp]
    pop rbp
    ret
NormalizeCorners ENDP

; -----------------------------------------------------------------------------
; DrawTriangle
; Receives: RCX points to three consecutive pairs of on-canvas DWORD X/Y values.
;           CurrentColor supplies the pixel color.
; Returns: Writes the three sides using DrawLine.
; Registers Used: RAX, RBX, RCX, RDX, R8-R10, RSP.
; Affected: RAX, RCX, RDX, R8-R10 and flags. Restores RBX and RSP.
; -----------------------------------------------------------------------------
DrawTriangle PROC FRAME
    push rbx
    .pushreg rbx
    sub rsp, 20h
    .allocstack 20h
    .endprolog

    mov rbx, rcx

    mov ecx, DWORD PTR [rbx]
    mov edx, DWORD PTR [rbx + 4]
    mov r8d, DWORD PTR [rbx + 8]
    mov r9d, DWORD PTR [rbx + 12]
    call DrawLine

    mov ecx, DWORD PTR [rbx + 8]
    mov edx, DWORD PTR [rbx + 12]
    mov r8d, DWORD PTR [rbx + 16]
    mov r9d, DWORD PTR [rbx + 20]
    call DrawLine

    mov ecx, DWORD PTR [rbx + 16]
    mov edx, DWORD PTR [rbx + 20]
    mov r8d, DWORD PTR [rbx]
    mov r9d, DWORD PTR [rbx + 4]
    call DrawLine

    add rsp, 20h
    pop rbx
    ret
DrawTriangle ENDP

; -----------------------------------------------------------------------------
; DrawCircle
; Receives: ECX/EDX = center, R8D/R9D = on-canvas radius point, both in canvas.
;           Radius = max(abs(x2 - centerX), abs(y2 - centerY)). Uses CurrentColor.
; Returns: Writes the midpoint circle to CanvasBuffer with edge clipping.
; Registers Used: RAX, RBX, RCX, RDX, RSI, RDI, R8-R13, RSP.
; Affected: RAX, RCX, RDX, R8-R11 and flags. Restores RBX, RSI, RDI, R12, R13, RSP.
; -----------------------------------------------------------------------------
DrawCircle PROC FRAME
    push rbx
    .pushreg rbx
    push rsi
    .pushreg rsi
    push rdi
    .pushreg rdi
    push r12
    .pushreg r12
    push r13
    .pushreg r13
    sub rsp, 20h
    .allocstack 20h
    .endprolog

    mov r12d, ecx
    mov r13d, edx
    mov esi, r8d
    sub esi, r12d
    jns HaveRadiusX
    neg esi
HaveRadiusX:
    mov eax, r9d
    sub eax, r13d
    jns HaveRadiusY
    neg eax
HaveRadiusY:
    cmp esi, eax
    jge StartCircle
    mov esi, eax

StartCircle:
    xor ebx, ebx                  ; x = 0, y = radius
    mov edi, 1
    sub edi, esi                  ; p = 1 - radius
CircleOctants:
    mCirclePoint add, ebx, add, esi
    mCirclePoint sub, ebx, add, esi
    mCirclePoint add, ebx, sub, esi
    mCirclePoint sub, ebx, sub, esi
    mCirclePoint add, esi, add, ebx
    mCirclePoint sub, esi, add, ebx
    mCirclePoint add, esi, sub, ebx
    mCirclePoint sub, esi, sub, ebx

    inc ebx
    cmp edi, 0
    jl UpdateCircleDecision
    dec esi
    sub edi, esi
    sub edi, esi
UpdateCircleDecision:
    mov eax, ebx
    shl eax, 1
    add edi, eax
    inc edi
    cmp ebx, esi
    jle CircleOctants

    add rsp, 20h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret
DrawCircle ENDP

; -----------------------------------------------------------------------------
; FloodFill
; Receives: ECX/EDX = starting X/Y. CurrentColor supplies the replacement color.
; Returns: Changes the four-connected region that matches the starting color.
;          Rejects an out-of-bounds seed or a matching replacement color.
; Registers Used: RAX, RCX, RDX, RSI, RDI, R8-R11, RSP.
; Affected: RAX, RCX, RDX, R8-R11, flags, CanvasBuffer and FillStackX/Y.
;           Restores RSI, RDI and RSP.
; -----------------------------------------------------------------------------
FloodFill PROC FRAME
    push rsi
    .pushreg rsi
    push rdi
    .pushreg rdi
    sub rsp, 28h
    .allocstack 28h
    .endprolog

    call GetPixel                 ; Preserves ECX and EDX
    cmp al, CurrentColor
    je FillDone
    movzx r9d, al                 ; Target color remains fixed during the fill
    xor r8d, r8d                  ; Number of pending points
    call QueueFillPixel

FillNext:
    test r8d, r8d
    jz FillDone
    dec r8d
    lea rax, FillStackX
    mov esi, DWORD PTR [rax + r8 * 4]
    lea rax, FillStackY
    mov edi, DWORD PTR [rax + r8 * 4]

    lea ecx, [rsi + 1]
    mov edx, edi
    call QueueFillPixel
    lea ecx, [rsi - 1]
    mov edx, edi
    call QueueFillPixel
    mov ecx, esi
    lea edx, [rdi + 1]
    call QueueFillPixel
    mov ecx, esi
    lea edx, [rdi - 1]
    call QueueFillPixel
    jmp FillNext

FillDone:
    add rsp, 28h
    pop rdi
    pop rsi
    ret
FloodFill ENDP

; -----------------------------------------------------------------------------
; QueueFillPixel
; Receives: ECX/EDX = candidate X/Y, R8D = stack count, R9B = target color.
;           CurrentColor differs from the target color.
; Returns: R8D increased by one if the cell was recolored and pushed.
; Registers Used: RAX, RCX, RDX, R8, R9, R10, R11.
; Affected: RAX, R8, R10, R11, flags and possibly one cell and stack entry.
;           Preserves the target color in R9B for FloodFill.
; -----------------------------------------------------------------------------
QueueFillPixel PROC
    mCanvasOffset QueueDone
    lea r10, CanvasBuffer
    cmp BYTE PTR [r10 + rax], r9b
    jne QueueDone
    cmp r8d, CANVAS_BYTES
    jae QueueDone

    ; Recolor before pushing so each cell can enter the stack only once.
    mov r11b, CurrentColor
    mov BYTE PTR [r10 + rax], r11b
    lea r10, FillStackX
    mov DWORD PTR [r10 + r8 * 4], ecx
    lea r10, FillStackY
    mov DWORD PTR [r10 + r8 * 4], edx
    inc r8d
QueueDone:
    ret
QueueFillPixel ENDP

; -----------------------------------------------------------------------------
; SaveCanvasToFile
; Receives: CanvasBuffer and the relative path drawing.bin.
; Returns: EAX = 1 if the complete canvas replaces drawing.bin, or 0 on error.
; Registers Used: RAX, RBX, RCX, RDX, R8-R11, RSP.
; Affected: RAX, RCX, RDX, R8-R11, flags and TempFileName. Restores RBX and RSP.
; -----------------------------------------------------------------------------
SaveCanvasToFile PROC FRAME
    push rbx
    .pushreg rbx
    sub rsp, 40h
    .allocstack 40h
    .endprolog

    ; Windows creates a unique, empty temporary file in the drawing directory.
    lea rcx, TempFolder
    lea rdx, TempPrefix
    xor r8d, r8d
    lea r9, TempFileName
    call GetTempFileNameA
    test eax, eax
    jz SaveFailed

    lea rcx, TempFileName
    mov edx, GENERIC_WRITE
    xor r8d, r8d                  ; Exclusive access to this staging file
    xor r9d, r9d                  ; Default security
    mov QWORD PTR [rsp + 20h], OPEN_EXISTING
    mov QWORD PTR [rsp + 28h], FILE_ATTRIBUTE_NORMAL
    or DWORD PTR [rsp + 28h], FILE_FLAG_WRITE_THROUGH
    mov QWORD PTR [rsp + 30h], 0  ; No template file
    call CreateFileA
    cmp rax, -1
    je RemoveTempFile
    mov rbx, rax

    mov rcx, rbx
    lea rdx, CanvasBuffer
    mov r8d, CANVAS_BYTES
    lea r9, [rsp + 38h]           ; Number of bytes written
    mov QWORD PTR [rsp + 20h], 0  ; Synchronous write
    call WriteFile
    mov DWORD PTR [rsp + 3Ch], eax
    mov rcx, rbx
    call CloseHandle
    test eax, eax
    jz RemoveTempFile
    cmp DWORD PTR [rsp + 3Ch], 0
    je RemoveTempFile
    cmp DWORD PTR [rsp + 38h], CANVAS_BYTES
    jne RemoveTempFile

    lea rcx, TempFileName
    lea rdx, FileName
    mov r8d, MOVEFILE_REPLACE_EXISTING
    call MoveFileExA
    test eax, eax
    jz RemoveTempFile
    mov eax, 1
    jmp SaveDone

RemoveTempFile:
    lea rcx, TempFileName
    call DeleteFileA
SaveFailed:
    xor eax, eax
SaveDone:
    add rsp, 40h
    pop rbx
    ret
SaveCanvasToFile ENDP

; -----------------------------------------------------------------------------
; LoadCanvasFromFile
; Receives: The relative path drawing.bin.
; Returns: EAX = 1 after a complete, valid file replaces CanvasBuffer.
;          EAX = 0 on error and the current canvas is preserved.
; Registers Used: RAX, RBX, RCX, RDX, RSI, RDI, R8-R11, RSP.
; Affected: RAX, RCX, RDX, R8-R11, flags, LoadBuffer and possibly CanvasBuffer.
;           Restores RBX, RSI, RDI and RSP.
; -----------------------------------------------------------------------------
LoadCanvasFromFile PROC FRAME
    push rbx
    .pushreg rbx
    push rsi
    .pushreg rsi
    push rdi
    .pushreg rdi
    sub rsp, 40h
    .allocstack 40h
    .endprolog

    lea rcx, FileName
    mov edx, GENERIC_READ
    mov r8d, FILE_SHARE_READ OR FILE_SHARE_DELETE
    xor r9d, r9d                  ; Default security
    mov QWORD PTR [rsp + 20h], OPEN_EXISTING
    mov QWORD PTR [rsp + 28h], FILE_ATTRIBUTE_NORMAL
    mov QWORD PTR [rsp + 30h], 0  ; No template file
    call CreateFileA
    cmp rax, -1
    je LoadFailed
    mov rbx, rax

    mov rcx, rbx
    lea rdx, LoadBuffer
    mov r8d, CANVAS_BYTES + 1     ; An extra byte detects oversized files
    lea r9, [rsp + 38h]
    mov QWORD PTR [rsp + 20h], 0  ; Synchronous read
    call ReadFile
    mov DWORD PTR [rsp + 3Ch], eax
    mov rcx, rbx
    call CloseHandle
    test eax, eax
    jz LoadFailed
    cmp DWORD PTR [rsp + 3Ch], 0
    je LoadFailed
    cmp DWORD PTR [rsp + 38h], CANVAS_BYTES
    jne LoadFailed

    lea rsi, LoadBuffer
    xor eax, eax
CheckLoadColor:
    cmp BYTE PTR [rsi + rax], COLOR_WHITE
    ja LoadFailed
    inc eax
    cmp eax, CANVAS_BYTES
    jb CheckLoadColor

    lea rdi, CanvasBuffer
    mov ecx, CANVAS_BYTES
    cld
    rep movsb
    mov eax, 1
    jmp LoadDone

LoadFailed:
    xor eax, eax
LoadDone:
    add rsp, 40h
    pop rdi
    pop rsi
    pop rbx
    ret
LoadCanvasFromFile ENDP

; -----------------------------------------------------------------------------
; ReadKeyInput
; Receives: ConsoleIn and the buffered keyboard event state.
; Returns: EAX = virtual key code, EDX = ASCII byte. Both zero on input failure.
; Registers Used: RAX, RCX, RDX, R8, R9, RSP plus volatile Win32 registers.
; Affected: RAX, RCX, RDX, R8-R11, flags and key state. Restores RSP.
; -----------------------------------------------------------------------------
ReadKeyInput PROC FRAME
    sub rsp, 28h
    .allocstack 28h
    .endprolog

    cmp KeyRepeats, 0
    jne ReturnKey
ReadEvent:
    mov rcx, ConsoleIn
    lea rdx, KeyRecord
    mov r8d, 1
    lea r9, KeyRecordsRead
    call ReadConsoleInputA
    test eax, eax
    jz ReadFailed
    cmp KeyRecordsRead, 1
    jne ReadEvent
    cmp WORD PTR [KeyRecord], KEY_EVENT
    jne ReadEvent
    movzx eax, WORD PTR [KeyRecord + INPUT_VK]
    lea rdx, SpaceDown
    cmp eax, VK_SPACE
    je CheckSinglePress
    lea rdx, SaveDown
    cmp eax, 'S'
    je CheckSinglePress
    lea rdx, LoadDown
    cmp eax, 'K'
    je CheckSinglePress
    cmp DWORD PTR [KeyRecord + INPUT_KEY_DOWN], 0
    je ReadEvent
    test eax, eax
    je ReadEvent
    mov ax, WORD PTR [KeyRecord + INPUT_REPEAT]
    test ax, ax
    jz ReadEvent
    mov KeyRepeats, ax
    jmp ReturnKey
CheckSinglePress:
    cmp DWORD PTR [KeyRecord + INPUT_KEY_DOWN], 0
    jne SingleKeyDown
    mov BYTE PTR [rdx], 0
    jmp ReadEvent
SingleKeyDown:
    ; Ignore key repeats for points and file operations.
    cmp BYTE PTR [rdx], 0
    jne ReadEvent
    mov BYTE PTR [rdx], 1
    mov KeyRepeats, 1
ReturnKey:
    dec KeyRepeats
    movzx eax, WORD PTR [KeyRecord + INPUT_VK]
    movzx edx, BYTE PTR [KeyRecord + INPUT_ASCII]
    jmp InputDone
ReadFailed:
    xor eax, eax
    xor edx, edx
InputDone:
    add rsp, 28h
    ret
ReadKeyInput ENDP

; -----------------------------------------------------------------------------
; RenderScreen
; Receives: CanvasBuffer, cursor coordinates and an initialized Windows console.
; Returns: EAX nonzero if all canvas and HUD rows were written. EAX = 0 on error.
; Registers Used: RAX, RBX, RCX, RDX, R8-R11, RSP.
; Affected: RAX, RCX, RDX, R8-R11, flags and ScreenRow. Restores RBX and RSP.
; -----------------------------------------------------------------------------
RenderScreen PROC FRAME
    push rbx
    .pushreg rbx
    sub rsp, 20h
    .allocstack 20h
    .endprolog

    xor ebx, ebx
RenderRow:
    imul eax, ebx, CANVAS_W
    lea r8, CanvasBuffer
    add r8, rax
    lea r9, ScreenRow
    xor ecx, ecx
RenderCell:
    movzx edx, BYTE PTR [r8 + rcx]
    mov eax, '#'
    cmp ebx, CursorY
    jne StoreCell
    cmp ecx, CursorX
    jne StoreCell
    mov eax, '+'
    mov edx, CURSOR_ATTR
StoreCell:
    mov WORD PTR [r9 + rcx * CHAR_INFO_SIZE], ax
    mov WORD PTR [r9 + rcx * CHAR_INFO_SIZE + CHAR_INFO_ATTR], dx
    inc ecx
    cmp ecx, CANVAS_W
    jb RenderCell

    mov ecx, ebx
    call WriteScreenRow
    test eax, eax
    jz RenderDone
    inc ebx
    cmp ebx, CANVAS_H
    jb RenderRow

    call DrawHUD
RenderDone:
    add rsp, 20h
    pop rbx
    ret
RenderScreen ENDP

; -----------------------------------------------------------------------------
; DrawHUD
; Receives: Cursor position, tool, color, vertex flags, palette and HUD strings.
; Returns: EAX nonzero if all HUD rows were written. EAX = 0 on console error.
; Registers Used: RAX, RCX, RDX, R8-R11, RSP.
; Affected: RAX, RCX, RDX, R8-R11, flags, HudStatus text and ScreenRow.
;           Restores RSP.
; -----------------------------------------------------------------------------
DrawHUD PROC FRAME
    sub rsp, 28h
    .allocstack 28h
    .endprolog

    movzx ecx, CurrentTool
    imul eax, ecx, TOOL_LABEL_SIZE
    lea r8, ToolLabels
    add r8, rax
    mov rax, QWORD PTR [r8]
    mov QWORD PTR [HudTool], rax
    mov eax, DWORD PTR [r8 + 8]
    mov DWORD PTR [HudTool + 8], eax

    mov BYTE PTR [HudPoints], '-'
    mov BYTE PTR [HudPoints + 2], '-'
    lea r8, ToolPoints
    mov al, BYTE PTR [r8 + rcx]
    test al, al
    jz FormatPosition
    add al, '0'
    mov BYTE PTR [HudPoints + 2], al
    mov al, HasAnchor
    add al, HasSecondVertex
    add al, '0'
    mov BYTE PTR [HudPoints], al

FormatPosition:
    mov ecx, CursorX
    lea rdx, HudX
    call FormatHudNumber
    mov ecx, CursorY
    lea rdx, HudY
    call FormatHudNumber
    movzx ecx, CurrentColor
    lea rdx, HudColor
    call FormatHudNumber

    lea rcx, HudStatus
    call BuildHUDRow

    lea r8, Palette
    lea r9, ScreenRow
    add r9, HUD_PALETTE_COLUMN * CHAR_INFO_SIZE
    xor ecx, ecx
ApplySwatch:
    movzx eax, BYTE PTR [r8 + rcx]
    shl ax, 4                     ; Background uses the palette entry
    or ax, COLOR_WHITE            ; White number on the black swatch
    test ecx, ecx
    jz StoreSwatch
    and ax, 0F0h                  ; Black numbers on the bright swatches
StoreSwatch:
    mov WORD PTR [r9 + rcx * (2 * CHAR_INFO_SIZE) + CHAR_INFO_ATTR], ax
    inc ecx
    cmp ecx, PALETTE_SIZE
    jb ApplySwatch

    mov ecx, CANVAS_H
    call WriteScreenRow
    test eax, eax
    jz HudDone

    lea rcx, HudMove
    call BuildHUDRow
    mov ecx, CANVAS_H + 1
    call WriteScreenRow
    test eax, eax
    jz HudDone

    lea rcx, HudShapes
    call BuildHUDRow
    mov ecx, CANVAS_H + 2
    call WriteScreenRow
    test eax, eax
    jz HudDone

    lea rcx, HudKeys
    call BuildHUDRow
    mov ecx, CANVAS_H + 3
    call WriteScreenRow
HudDone:
    add rsp, 28h
    ret
DrawHUD ENDP

; -----------------------------------------------------------------------------
; FormatHudNumber
; Receives: ECX = unsigned number 0-99, RDX = address of two output bytes.
; Returns: The two ASCII decimal digits at [RDX], including a leading zero.
; Registers Used: RAX, RCX, RDX.
; Affected: RAX, CL and arithmetic flags.
; -----------------------------------------------------------------------------
FormatHudNumber PROC
    mov eax, ecx
    mov cl, 10
    div cl                        ; AL = tens, AH = ones
    add ax, 3030h
    mov WORD PTR [rdx], ax
    ret
FormatHudNumber ENDP

; -----------------------------------------------------------------------------
; BuildHUDRow
; Receives: RCX = address of a null-terminated ASCII string.
; Returns: ScreenRow contains text truncated or padded to CANVAS_W cells.
; Registers Used: RAX, RCX, RDX, R8.
; Affected: RAX, RCX, RDX, R8 and flags.
; -----------------------------------------------------------------------------
BuildHUDRow PROC
    lea r8, ScreenRow
    xor edx, edx
CopyText:
    movzx eax, BYTE PTR [rcx]
    test eax, eax
    jz PadRow
    mov WORD PTR [r8 + rdx * CHAR_INFO_SIZE], ax
    mov WORD PTR [r8 + rdx * CHAR_INFO_SIZE + CHAR_INFO_ATTR], COLOR_WHITE
    inc rcx
    inc edx
    cmp edx, CANVAS_W
    jb CopyText
    ret
PadRow:
    mov WORD PTR [r8 + rdx * CHAR_INFO_SIZE], ' '
    mov WORD PTR [r8 + rdx * CHAR_INFO_SIZE + CHAR_INFO_ATTR], COLOR_WHITE
    inc edx
    cmp edx, CANVAS_W
    jb PadRow
    ret
BuildHUDRow ENDP

; -----------------------------------------------------------------------------
; WriteScreenRow
; Receives: ECX = logical row, ScreenRow = one completed row of CHAR_INFO cells.
; Returns: EAX nonzero if the entire row was written. EAX = 0 on error.
; Registers Used: RAX, RCX, RDX, R8, R9, RSP and volatile Win32 registers.
; Affected: RAX, RCX, RDX, R8-R11 and flags may change. Restores RSP.
; -----------------------------------------------------------------------------
WriteScreenRow PROC FRAME
    sub rsp, 38h
    .allocstack 38h
    .endprolog

    ; SMALL_RECT consists of Left, Top, Right and Bottom, all 16-bit.
    movzx eax, WindowLeft
    mov WORD PTR [rsp + 28h], ax
    add eax, CANVAS_W - 1
    mov WORD PTR [rsp + 2Ch], ax
    movzx eax, WindowTop
    add eax, ecx
    mov WORD PTR [rsp + 2Ah], ax
    mov WORD PTR [rsp + 2Eh], ax
    mov rax, QWORD PTR [rsp + 28h]
    mov QWORD PTR [rsp + 30h], rax

    mov rcx, ConsoleOut
    lea rdx, ScreenRow
    mov r8d, (1 SHL 16) OR CANVAS_W
    xor r9d, r9d
    lea rax, [rsp + 28h]
    mov QWORD PTR [rsp + 20h], rax
    call WriteConsoleOutputA
    test eax, eax
    jz RowDone
    mov rdx, QWORD PTR [rsp + 28h]
    xor eax, eax
    cmp rdx, QWORD PTR [rsp + 30h]  ; Windows returns the rectangle it wrote
    sete al
RowDone:
    add rsp, 38h
    ret
WriteScreenRow ENDP

END
