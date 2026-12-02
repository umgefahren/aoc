; Advent of Code 2026, day 2, both parts. x86-64 Linux, no libc, no linker.
;
;   build:  nasm -f bin -o combined-asm combined.asm && chmod +x combined-asm
;   run:    ./combined-asm < input.txt
;
; Computes the same numbers as combined.rs. Colours sit on a wheel
; r o y g b v; a step from colour a to colour b costs the forward distance
; around the wheel, where staying on the same colour costs a full turn (6).
;
;   p1: total cost of the input string, starting on 'r'.
;       Done 16 characters at a time with three table lookups (pshufb).
;
;   p2: the greedy "always take the most expensive remaining step" order.
;       That loop has a closed form. From any colour the most expensive step
;       is to stay (6), then one colour back (5), two back (4), ... so greedy
;       uses up r, then v, b, g, y, o, and never returns to a colour. Every
;       step costs 6 except that each backwards hop loses its hop length, and
;       the hops add up to the distance from r back to the last colour used:
;
;           p2 = 6 * N - (6 - m)      m = lowest of o=1 y=2 g=3 b=4 v=5 present
;           p2 = 6 * N                if the input is only r's (m = 6 below)
;
; Headers, code and tables are one page; a normal input and the output
; buffer fit in one more zero-filled page, kept apart from the code so stores
; never look like self-modifying code to the CPU. No stack use. Four
; syscalls: read, read (returns 0 = EOF), write, exit_group.
; Needs SSSE3 and SSE4.1.

BITS 64

BASE      equ 0x400000
DATA      equ BASE + 0x1000   ; writable memory starts on its own page
INPUT_CAP equ 128 * 1024

        org     BASE

; ---------------------------------------------------------------- ELF header
ehdr:   db      0x7F, "ELF", 2, 1, 1, 0 ; 64-bit, little endian, version 1, SysV
        dq      0
        dw      2                       ; e_type      ET_EXEC
        dw      62                      ; e_machine   x86-64
        dd      1                       ; e_version
        dq      _start                  ; e_entry
        dq      phdr - ehdr             ; e_phoff
        dq      0                       ; e_shoff
        dd      0                       ; e_flags
        dw      64                      ; e_ehsize
        dw      56                      ; e_phentsize
        dw      3                       ; e_phnum
        dw      64, 0, 0                ; e_shentsize, e_shnum, e_shstrndx

phdr:   dd      1                       ; PT_LOAD: headers, code, constants
        dd      5                       ; read + execute
        dq      0                       ; p_offset
        dq      BASE                    ; p_vaddr
        dq      BASE                    ; p_paddr
        dq      file_end - ehdr         ; p_filesz
        dq      file_end - ehdr         ; p_memsz
        dq      0x1000                  ; p_align

        dd      1                       ; PT_LOAD: zero-filled data, nothing in the file
        dd      6                       ; read + write
        dq      0x1000                  ; p_offset
        dq      DATA                    ; p_vaddr
        dq      DATA                    ; p_paddr
        dq      0                       ; p_filesz
        dq      mem_end - DATA          ; p_memsz
        dq      0x1000                  ; p_align

        dd      0x6474E551              ; PT_GNU_STACK
        dd      6                       ; read + write
        dq      0, 0, 0, 0, 0
        dq      16

; Writes eax in decimal, backwards, ending just before rdi. r9 = 0xCCCCCCCD.
; Clobbers rax, rcx, rdx; leaves rdi on the first digit.
%macro PUT_DEC 0
%%digit:
        mov     edx, eax
        imul    rdx, r9
        shr     rdx, 35                 ; edx = eax / 10
        lea     ecx, [rdx + rdx*4]
        add     ecx, ecx
        sub     eax, ecx                ; eax = eax % 10
        add     al, '0'
        dec     rdi
        mov     [rdi], al
        mov     eax, edx
        test    eax, eax
        jnz     %%digit
%endmacro

; ---------------------------------------------------------------------- code
_start:
        ; The walk starts on 'r': put one just in front of the input, so the
        ; first character has a "previous" like every other one.
        mov     byte [input - 1], 'r'

        ; Read all of stdin. One read normally returns everything; the loop
        ; is what makes that safe when stdin is a pipe.
        mov     esi, input
        xor     eax, eax
.read:  add     esi, eax                ; skip what the last read delivered
        mov     edx, input + INPUT_CAP
        sub     edx, esi                ; room left
        xor     edi, edi                ; fd 0
        xor     eax, eax                ; SYS_read
        syscall
        test    rax, rax
        jg      .read

        ; Drop the trailing newline. On empty input this looks at the 'r'
        ; in front of the buffer, which is not a newline.
        xor     eax, eax
        cmp     byte [rsi - 1], 10
        sete    al
        sub     rsi, rax                ; rsi = end of the colours
        mov     ebx, input
        mov     r8d, esi
        sub     r8d, ebx                ; r8d = N

        movdqa  xmm8, [nibble]
        movdqa  xmm9, [lut_cur]
        movdqa  xmm10, [lut_prev]
        movdqa  xmm11, [lut_cost]
        pxor    xmm6, xmm6              ; zero
        pxor    xmm7, xmm7              ; p1, as two 64-bit partial sums
        pcmpeqd xmm5, xmm5              ; running minimum of lut_prev values

        ; Each round prices the 16 steps that end on characters rbx..rbx+15.
        ; Bits 1-4 of a character tell the six
        ; colours (and newline, and the zero bytes after the input) apart,
        ; so they index the tables. Running one position past the end makes
        ; sure the last colour shows up as a "previous" for the minimum.
.steps: movdqu  xmm0, [rbx]             ; where each step ends
        movdqu  xmm1, [rbx - 1]         ; where it starts
        psrlw   xmm0, 1
        psrlw   xmm1, 1
        pand    xmm0, xmm8
        pand    xmm1, xmm8
        movdqa  xmm2, xmm9
        pshufb  xmm2, xmm0              ; end:   wheel position + 6
        movdqa  xmm3, xmm10
        pshufb  xmm3, xmm1              ; start: wheel position, r counted as 6
        pminub  xmm5, xmm3
        psubb   xmm2, xmm3              ; 0..10, or top bit set past the end
        movdqa  xmm4, xmm11
        pshufb  xmm4, xmm2              ; cost 1..6, or 0 past the end
        psadbw  xmm4, xmm6              ; sum of 8 + sum of 8
        paddq   xmm7, xmm4
        add     rbx, 16
        cmp     rbx, rsi
        jbe     .steps

        movhlps xmm0, xmm7
        paddq   xmm7, xmm0
        movd    r10d, xmm7              ; r10d = p1

        movdqa  xmm0, xmm5              ; smallest of the 16 minimum bytes
        psrlw   xmm0, 8
        pminub  xmm5, xmm0
        phminposuw xmm5, xmm5
        movd    edx, xmm5
        movzx   edx, dx                 ; edx = m (6 if only r's were seen)
        lea     eax, [r8 + r8*2]
        lea     eax, [rdx + rax*2 - 6]  ; eax = p2 = 6N - 6 + m

        ; Build "p1: <n>\np2: <n>\n" backwards, then write it in one go.
        mov     r9d, 0xCCCCCCCD
        mov     edi, out_end - 1
        mov     byte [rdi], 10
        PUT_DEC                         ; p2
        sub     rdi, 5
        mov     dword [rdi + 1], 'p2: '
        mov     byte [rdi], 10
        mov     eax, r10d
        PUT_DEC                         ; p1
        sub     rdi, 4
        mov     dword [rdi], 'p1: '

        mov     esi, edi
        mov     edx, out_end
        sub     edx, edi
        mov     eax, 1                  ; SYS_write
        mov     edi, eax                ; fd 1
        syscall

        mov     eax, 231                ; SYS_exit_group
        xor     edi, edi
        syscall

; ---------------------------------------------------------------------- data
; Table index = bits 1-4 of the character:
;   b = 1, g = 3, o = 7, r = 9, v = 11, y = 12; newline = 5, zero byte = 0.
        align   64, db 0
nibble:   times 16 db 0x0F
;                  0     b     .     g     .     \n    .     o
lut_cur:  db       0xC0, 10,   0xC0, 9,    0xC0, 0xC0, 0xC0, 7
;                  .     r     .     v     y     .     .     .
          db       0xC0, 6,    0xC0, 11,   8,    0xC0, 0xC0, 0xC0
;                  0  b  .  g  .  \n .  o  .  r  .  v  y  .  .  .
lut_prev: db       6, 4, 6, 3, 6, 6, 6, 1, 6, 6, 6, 5, 2, 6, 6, 6
; cost of a step by (end + 6 - start): a multiple of 6 is a full turn
lut_cost: db       6, 1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 0, 0, 0, 0, 0

file_end:

; ------------------------------------------------ zero-filled writable memory
absolute DATA
outbuf: resb    31
out_end:
        resb    1                       ; the starting 'r' goes here
input:  resb    INPUT_CAP + 32          ; + slack for the 16-byte loads
mem_end:
