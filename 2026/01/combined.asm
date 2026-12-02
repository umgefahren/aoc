; Advent of Code 2026, day 1, both parts. x86-64 Linux, no libc, no linker.
;
;   build:  nasm -f bin -o combined-asm combined.asm && chmod +x combined-asm
;   run:    ./combined-asm < input.txt
;
; Same algorithm as combined.c: count how often each 3-digit id occurs, then
; p1 = product of the 3 most frequent ids, p2 = product of the 3 least frequent
; ids that occur at all. Ties go to the lower id, exactly like the C version.
;
; Where the time goes is process startup, so the file is laid out to make the
; kernel do as little as possible:
;   - headers and code are one 600-byte page; nothing to link or relocate
;   - the counters and the input share three zero-filled pages for a normal
;     input, on separate pages from the code so stores never look like
;     self-modifying code to the CPU
;   - no stack use, no runtime init
;   - four syscalls in total: read, read (returns 0 = EOF), write, exit_group

BITS 64

BASE      equ 0x400000
DATA      equ BASE + 0x1000   ; writable memory starts on its own page
INPUT_CAP equ 128 * 1024        ; max input size; keeps every count below 32768
IDS       equ 1000
ASCII     equ '0' * 111         ; what three ASCII digits add to 100a + 10b + c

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

        ; Count the ids. Every record is "ddd\n"; the last '\n' is optional.
        mov     ebx, input
        sub     rsi, 3                  ; last address a record can start at
        cmp     rbx, rsi
        ja      .counted
        align   16
.count: movzx   eax, byte [rbx]
        movzx   ecx, byte [rbx + 1]
        movzx   edx, byte [rbx + 2]
        lea     eax, [rax + rax*4]      ; 5a
        lea     eax, [rcx + rax*2]      ; 10a + b
        lea     eax, [rax + rax*4]      ; 50a + 5b
        lea     eax, [rdx + rax*2]      ; 100a + 10b + c, still ASCII-biased
        add     rbx, 4
        inc     word [hist - 2*ASCII + rax*2]
        cmp     rbx, rsi
        jbe     .count
.counted:

        ; One pass over the counters keeps the best three of each kind as
        ; packed 32-bit keys, so a single compare orders them:
        ;   most frequent:   count << 16 | (0xFFFF - id)    bigger is better
        ;   least frequent:  (count - 1) << 16 | id         smaller is better
        ; An unused id has count - 1 = 0xFFFFFFFF and never qualifies.
        mov     r10d, 0x0000FFFF        ; r10 >= r11 >= r12: the three largest
        mov     r11d, r10d
        mov     r12d, r10d
        xor     r8d, r8d                ; count to beat = count in r12
        mov     r13d, 0xFFFF0000        ; r13 <= r14 <= r15: the three smallest
        mov     r14d, r13d
        mov     r15d, r13d
        mov     r9d, 0xFFFF             ; count-1 to beat = that of r15
        xor     ecx, ecx                ; id
        align   16
.scan:  movzx   eax, word [hist + rcx*2]
        cmp     eax, r8d
        ja      .new_max
.max_done:
        dec     eax
        cmp     eax, r9d
        jb      .new_min
.min_done:
        inc     ecx
        cmp     ecx, IDS
        jne     .scan

        ; Unpack the ids and multiply.
        not     r10d
        not     r11d
        not     r12d
        movzx   eax, r10w
        movzx   edx, r11w
        imul    eax, edx
        movzx   edx, r12w
        imul    eax, edx
        mov     r8d, eax                ; r8d = p1
        movzx   eax, r13w
        movzx   edx, r14w
        imul    eax, edx
        movzx   edx, r15w
        imul    eax, edx                ; eax = p2

        ; Build "p1: <n>\np2: <n>\n" backwards, then write it in one go.
        mov     r9d, 0xCCCCCCCD
        mov     edi, out_end - 1
        mov     byte [rdi], 10
        PUT_DEC                         ; p2
        sub     rdi, 5
        mov     dword [rdi + 1], 'p2: '
        mov     byte [rdi], 10
        mov     eax, r8d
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

        ; Rare paths, kept out of the scan loop. eax must survive .new_max.
.new_max:
        mov     edx, eax
        shl     edx, 16
        or      edx, 0xFFFF
        sub     edx, ecx
        mov     r12d, edx               ; replaces the third, then bubbles up
        cmp     r12d, r11d
        jbe     .max_sorted
        xchg    r12d, r11d
        cmp     r11d, r10d
        jbe     .max_sorted
        xchg    r11d, r10d
.max_sorted:
        mov     r8d, r12d
        shr     r8d, 16
        jmp     .max_done

.new_min:
        mov     edx, eax
        shl     edx, 16
        or      edx, ecx
        mov     r15d, edx
        cmp     r15d, r14d
        jae     .min_sorted
        xchg    r15d, r14d
        cmp     r14d, r13d
        jae     .min_sorted
        xchg    r14d, r13d
.min_sorted:
        mov     r9d, r15d
        shr     r9d, 16
        jmp     .min_done

file_end:

; ------------------------------------------------ zero-filled writable memory
absolute DATA
outbuf: resb    32
out_end:
hist:   resw    IDS
input:  resb    INPUT_CAP
mem_end:
