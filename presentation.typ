#import "style/kit-slides.typ": *

#show: kit-theme.with(
  title: [Rust for Linux],
  subtitle: [Rust Programming Language in the Linux Kernel],
  author: [Le Viet Hoang Jimmy Nguyen],
  // short-title: [Rust for],
  // group-logo: image("Path to your group's logo"),
  date: [02.07.2025],
  language: "en",
  institute: [ITEC OS],
  // show-page-count: true,
)

#show link: set text(fill: blue)
#show link: underline
#show "Rust": smallcaps

#title-slide(
  // banner: image("assets/kit/banner.jpg")
)

#section-slide(title: [Memory Safety])

#slide(title: [Memory #[_Un_]safety])[
  - Use after free, double free, _(memory leak)_
  - Data races
  - Buffer overflow (OOB)
  - (Use of) unintialized memory

  #show: later

  #kit-example-block(title: [Alex Geynor])[
    _"If you have a very large (millions of lines of code) codebase, written in a memory-unsafe programming language (such as C or C++), you can expect at least *65% of your security vulnerabilities to be caused by memory unsafety*."_ @geynor
  ]
]

#slide(title: [Memory Unsafety at Scale])[
  - *Chromium*: _"Around *70%* of our high severity security bugs are memory unsafety problems (that is, mistakes with C/C++ pointers). Half of those are use-after-free bugs."_ @chromium

  - *Android*: _"Use-after-free (UAF), integer overflows, and out of bounds (OOB) reads/writes comprise *90%* of vulnerabilities with OOB being the most common."_ @android

  - *Microsoft*: _"*\~70%* of the vulnerabilities Microsoft assigns a CVE each year continue to be memory safety issues"_ @microsoft

  - *Apple*: iOS 12 with _*66.3%*_, macOS 10.14 with *88.2%* @apple
]

// #slide(title: [The Consequences of Memory Unsafety])[
//   // #figure(
//   //   image("assets/r4l/image_2025-07-01_033517883.png", width: 70%),
//   //   caption: [Vulnerabilities in the Linux Kernel by types/categories from @cvedetails],
//   //   kind: table
//   // )

//   - The "Heartbleed" CVE in OpenSSL
// ]

#section-slide(title: [Rust Programming Language])

#slide(title: [Rust Programming Language])[
  - Low-level programming language
  - Created in 2006, officially sponsored by Firefox in 2009, first stable release in 2012

  #kit-example-block(title: [The "trade offer"])[
    *You lose: *Architectural freedom, you have to follow specific architecture and you have to make certain semantics explicit

    *You gain: *Memory safety and thread safety at _compile time_, at a performance similar to C
  ]
]

#slide(title: [Architecture in Rust: Ownership Model (1)])[
  From the Rust book @rust_book
  
  #kit-info-block(title: [Ownership])[
    Data always has a single "owner" *responsible for dropping or freeing the value* when the owner goes out of scope.
  ]
  
  #kit-info-block(title: [References and Borrowing])[
    *Passing a value to a function would transfer ownership.* You can have the function *borrow* the value instead, by using one of
    *two types of references* _(similar to smart pointers in C++)_
    - *Shared reference* `&x`, "read-only"

    - *Mutable reference* `&mut x`, "write"
    You can either have *many shared references*, _or_ a *single mutable reference*.

  ]
  // NOTE: What about linked lists? What if you need multiple shared references?
]

#slide(title: [Architecture in Rust: Ownership Model (2)])[
  #kit-example-block(title: [Special data structures])[
    - `Box<T>`, for heap allocations // NOTE: Ownership makes it trivial to decide when to free the memory
    - `Rc<T>` and `Arc<T>`, (#[*A*]tomically) #[*R*]eference-#[*C*]ounted values for shared ownership
    - `Cell<T>`, a _shareable mutable container?_ // NOTE: because there can only be one shared reference at a time. works by swapping values smartly and requires unsafe.
    - `Send` and `Sync` traits, to mark types with specific thread safety properties
    // - `LinkedList<T>`, ...a  linked list. See #link("https://rust-unofficial.github.io/too-many-lists/")["Learning Rust With Entirely Too Many Linked Lists"]
  ]

  #kit-alert-block(title: [The `unsafe` keyword])[
    Code or interfaces, whose memory safety cannot be verified by the type system. See #link("https://doc.rust-lang.org/nomicon/index.html")["The Rustonomicon"]
    // NOTE: Does this not break the memory safety guarantees? No, the idea is to extend the scope of safe code, not to lift the boundary completely. You can use unsafe techniques while still creating a safe interface for it. Keeping unsafe in a limited scope makes it easier to reason about safety, most often accompanied with a SAFETY comment. If you encounter memory bugs, you know it has to be inside an unsafe block.
  ]

  #kit-info-block(title: [Lifetimes])[
    Constructs that *specify a minimum duration a specific value has to live* to the compiler.
  ]
]

#slide(title: [Example: `struct file`])[
  #toolbox.side-by-side[
    #show: set text(size: 16pt)
    
    `struct file;` represents an open file, like read mode, current position, and a reference count
    
    - Rust must show the strict semantics regarding references and thread safety explicitly
    - Implementing the traits is `unsafe`, because the Rust compiler cannot verify that the `struct` upholds those properties
      - `unsafe` usually has a `// SAFETY:` comment to reason about the safety
  ][
    #show raw: set text(size: 10pt)
    ```rs
    // /rust/kernel/fs.rs:183
    
    // SAFETY: This file is known to not have any active `fdget_pos` calls that did not take the
    // `f_pos_lock` mutex, so it is safe to transfer it between threads.
    unsafe impl Send for File {}
    
    // SAFETY: This file is known to not have any active `fdget_pos` calls that did not take the
    // `f_pos_lock` mutex, so it is safe to access its methods from several threads in parallel.
    unsafe impl Sync for File {}

    // SAFETY: The type invariants guarantee that `File` is always ref-counted. This implementation
    // makes `ARef<File>` own a normal refcount.
    unsafe impl AlwaysRefCounted for File {
        /* .. */
    }
    ```
  ]

]

#slide(title: [Architecture in Rust: Type System (1)])[
  #toolbox.side-by-side[
    #kit-info-block(title: [Enums @rust_book])[
      A type that can be one of a few different variants. Has elements of both "traditional" enums and C unions. Also known as "Algebraic Data Types" from functional programming.
    ]

    - Very important enums include `Option<T>` for optional/nullable values and `Result<T, E>` for fallible operations.
    - Errors can be implemented as Enums as well
  ][
     ```rs
      enum IpAddrKind {
          V4,
          V6,
      }
      
      // Can contain values?
      enum IpAddr {
          V4(u8, u8, u8, u8),
          V6(String),
      }

      let home = IpAddr::V4(127, 0, 0, 1);
      ```
  ]
    // maybe reminds you of C unions?
]

// #slide(title: [Architecture in Rust: Type System (2)])[
//   #show raw: set text(size: 10pt)

//   #toolbox.side-by-side[
//     ```rs
//       // "Nullable" values
//       enum Option<T> {
//           Some(T),
//           None
//       }

//       // Values from fallible operations
//       enum Result<T, E> {
//          Ok(T),
//          Err(E),
//       }

//       fn increment_wrong(opt: Option<i32>) -> i32 {
//           return opt + 1; // Does not compile!
//                           // The case where opt is
//                           // None must be handled
//       }
//     ```
//     ][
//     ```rs
//     fn increment_match(opt: Option<i32>) -> i32 {
//         match (opt) {
//                 Some(x) => return x + 1,
//                 None => return 1,
//             }
//         }
//     }

//     fn increment_unwrap(opt: Option<i32>) -> i32 {
//         // We *choose* to panic/crash explicitly
//         // if opt is None
//         return opt.unwrap();
//     }
//     ```

//     You get to choose how you handle it, but you must handle it!
//     ]
// ]

#slide(title: [Architecture in Rust: Type System (2)])[
    Using the type system to add "state semantics".

    #kit-example-block(title: [Example with `pcap` _(network packet capture)_])[

      A `Capture` can either be inactive or active.

      Call `.open()` on `Capture<Inactive>` to create a `Capture<Active>`.

      #show raw: set text(size: 12pt)

      ```rs
        let device = Device::lookup().unwrap();
        let cap_inactive = Capture::from_device(device).unwrap(); // Capture<Inactive>
        let cap_active = cap.open().unwrap();                     // Capture<Active>
        let cap_broken = cap.open().unwrap();                     // ! Fails to compile !

      ```
      The type system ensures the compiler does not allow calling `.open()` on an active capture!
    ]
]

#slide(title: [Interoperability with C: FFI])[
  #toolbox.side-by-side[
    - Rust uses LLVM as a codegen backend, resulting in binaries compatible with the C ABI

    - Tools like #link("https://github.com/rust-lang/rust-bindgen")[`bindgen`] and #link("https://github.com/rust-lang/cc-rs")[`cc`] can automatically generate FFI

    - All FFI must be marked with `unsafe`, because the Rust compiler cannot reason about external code
  ][
    #show: align.with(horizon)
    #show raw: set text(11pt)
    ```rs
    use libc::size_t;

    #[link(name = "some_lib")]
    unsafe extern "C" {
        fn increment_by_one(x: size_t) -> size_t;
    }

    fn main() {
        let x = unsafe { increment_by_one(1) };
        println!("{}", x);
    }
    ```
  ]
]

#section-slide(title: [Rust for Linux])

#slide(title: [The "Rust for Linux" Project])[
  #toolbox.side-by-side[
    - Started in 2020
    
    - _"Rust for Linux is the project adding support for the Rust language to the Linux kernel."_
    - Currently 10 maintainers @kernelmnt
  ][
    #figure(
      caption: [Logo of Rust for Linux @r4l],
      image("assets/r4l/Rust_for_Linux_logo.svg")
    )
  ]
]

#slide(title: [Rust Support])[
  #show: set text(size:16pt)

  Rust support means setting up the *toolchain and infrastructure* to create *Rust bindings* for existing Linux kernel components.
  
  - Integrating *Rust tools* into the build process (`rustc, rusttest, rustfmt, rustdoc, clippy, rust-analyzer`)
    - Adding build configuration options for Rust in `Config -> Kernel Hacking -> Rust Hacking`
  - Integrating `bindgen` for *C bindings* and creating *wrappers* around generated C bindings for safe Rust usage
  - Rust `std` cannot be used, so *custom implementations* were written for `alloc, sync, time`
  - *Policies* regarding "Rust reference drivers" and duplicated drivers

  Rust support was added in December 2022 _(Linux 6.1)_ and additional *toolchain improvements* were made in 2024 _(Linux 6.2 and 6.3)_.
  
  /*
  export rust_common_flags := --edition=2021 \
                            -Zbinary_dep_depinfo=y \
                            -Astable_features \
                            -Dnon_ascii_idents \
                            -Dunsafe_op_in_unsafe_fn \
                            -Wmissing_docs \
                            -Wrust_2018_idioms \
                            -Wunreachable_pub \
                            -Wclippy::all \
                            -Wclippy::ignored_unit_patterns \
                            -Wclippy::mut_mut \
                            -Wclippy::needless_bitwise_bool \
                            -Aclippy::needless_lifetimes \
                            -Wclippy::no_mangle_with_rust_abi \
                            -Wclippy::undocumented_unsafe_blocks \
                            -Wclippy::unnecessary_safety_comment \
                            -Wclippy::unnecessary_safety_doc \
                            -Wrustdoc::missing_crate_level_docs \
                            -Wrustdoc::unescaped_backticks
    */
]

#section-slide(title: [Rust _in_ the \ Linux Kernel])

#slide(title: ["Amount" of Rust in the Linux Kernel])[
  #kit-example-block(title: [`tokei` output on Linux 6.15.4 source code])[
  #show raw: set text(size: 11pt)
      ```
$ tokei --type="C,C Header,Makefile,Perl,Python,Shell,Rust"
===============================================================================
 Language            Files        Lines         Code     Comments       Blanks
===============================================================================
 C                   35284     25096570     18698284      2786985      3611301
 C Header            25712     10208218      7928613      1521040       758565
 Makefile             3082        81918        56500        13051        12367
 Perl                   60        42748        33413         3839         5496
 Python                295        88119        69929         5458        12732
 Shell                 986       189445       131929        23927        33589
-------------------------------------------------------------------------------
 Rust                  130        20179        14627         2898         2654
 |- Markdown           115         9797          930         6673         2194
 (Total)                          29976        15557         9571         4848
      ```
  ]
]

#slide(title: [Rust Components in Upstream Kernel])[
  #show: text.with(size: 16pt)
  - *Rust bindings* in `rust` and the associated toolchain in Makefiles
  
  - *Null Block Driver* at `drivers/block/rnull.rs`
  - *DRM Panic QR code generator* at `drivers/gpu/drm/drm_panic_qr.rs`
  - *ASIX PHY Driver* at `drivers/net/phy/ax88796b_rust.rs`
    - Marks the first _actual_ driver ever merged into the Linux kernel (in version 6.8) and is used as a #link("https://rust-for-linux.com/rust-reference-drivers")[Rust Reference Driver]
  - *AMCC QT2025 PHY Driver* _(Applied Micro Circuits Corporation)_ at `drivers/net/phy/qt2025.rs`
  - *Nova GPU Driver* at `drivers/gpu/nova-core`
    - In development, currently focused on creating Rust bindings for relevant subsystems first
]

#slide(title: [Interesting kernel-related Rust Projects])[
  - Android #link("https://android.googlesource.com/kernel/common/+/refs/heads/android16-6.12/drivers/staging/android/ashmem_rust.rs")[`ashmem`] _(Anonymous Shared Memory Subsystem for Android)_, a new memory allocator
  - #link("https://nouveau.freedesktop.org/")[nouveau], a driver for NVIDIA graphics cards
  - Asahi Lina's #link("https://asahilinux.org/2022/11/tales-of-the-m1-gpu/")[Apple AGX GPU driver]
      // - drm_sched, which there were disagreements about and resulted in lina writing her own scheduler
      // - On indefinite hiatus
  - #link("https://en.wikipedia.org/wiki/RedoxOS")[RedoxOS], a OS written in Rust with its own microkernel
]

#slide(title: [The Roadblocks of Rust Integration])[
  // #show: set text(size: 16pt)
  - The *C interfaces must be modeled _exactly_* in the Rust interface, including semantics
    - This includes *user-specified, high level guarantees* that are not necessarily well documented, like in the DRM scheduler discourse @corbet
    // - *Poor architecture* can make it impossible to model it safely in rust
    // - If that happens, clarifications must be made by communicating with maintainers or even *changing the C code* itself

  - Maintaining a *multi-language codebase* is hard
    - Adoption is slow and there is a general lack of maintainers

  - The current Rust support still relies on #link("https://rust-for-linux.com/unstable-features")["unstable" features]

  - *GCC support* @ojeda2025, as GCC is currently the default compiler for the Linux Kernel (see #link("https://github.com/rust-lang/rustc_codegen_gcc")[`rustc_codegen_gcc`]) @kernel
]

#slide(title: [Outlook of Rust for Linux])[
  #show: text.with(size: 16pt)
  - _"I was *expecting updates to be faster*, but part of the problem is that old-time kernel developers are *used to C and don't know Rust*. They're not exactly excited about having to learn a new language that is, in some respects, very different. So there's been some *pushback on Rust*."_ - Linus Torvalds @vaughan2
  
  - _"I think Rust guys don't really know that they have already won. Both Linus and GregKH want to give Rust a chance, that a *huge* win."_ - Anonymous kernel maintainer \#2 @ojeda2025 (Slide 78)
  
  - _"There is basic Rust support in the kernel now, but it is focused on driver code. There is currently no plan to support core-kernel code written in Rust, [...]"_, partly because of the missing `gcc` support @corbet2

  - Rust support is still considered experimental, but the introduction of the first drivers written in Rust are a big step forward
]

#slide(title: [Summary])[
  - Rust is a *programming language* designed around *memory safety*
    - Specific architecture must be followed and semantics must be made explicit

  - The "Rust for Linux" project has been going since 2020 and has successfully *added Linux support in 2022*

  - Rust support includes the toolchain and infrastructure, as well as *bindings and wrappers* around the C interface

  - Basic drivers and components have been written in Rust, but Rust support is *still considered experimental*
]

#slide(title: [Bibliography])[
  #set text(size: 9pt)
  #bibliography(title: none, "bib.bib")
]