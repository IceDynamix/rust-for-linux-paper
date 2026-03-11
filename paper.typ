#import "style/ieee.typ": ieee
#import "helper.typ": todo

#show: ieee.with(
  title: [Rust for Linux],
  abstract: [
    Linux kernel development must consider memory and thread safety very carefully. It also needs a high level of performance. The Rust programming language is designed to guarantee memory safety and thread safety at compile time. This could help prevent a large number of bugs in the Linux Kernel. 
    
    In this paper, we explore the Rust programming language in the context of the Linux kernel. We also look at the progress of the _Rust for Linux_ project and how exactly Rust is supported and integrated in the Linux kernel.
  ],
  authors: (
    (
      name: "Le Viet Hoang Jimmy Nguyen",
      // department: [Co-Founder],
      // organization: [Typst GmbH],
      // location: [Berlin, Germany],
      // email: "haug@typst.app"
    ),
  ),
  // index-terms: ("Scientific writing", "Typesetting", "Document creation", "Syntax"),
  bibliography: bibliography("bib.bib"),
  figure-supplement: [Fig.]
)

#show "Rust": smallcaps
#show "C++": box("C++")

// #set figure(placement: auto)
#set quote(block: true)

= Memory Safety <memory_safety>

The Linux Kernel mainly uses the C programming language. Low-level code written for high performance requires careful memory management. Mismanagement can result in multiple categories of errors, such as use after free, double free, data races, buffer overflow (OOB), and use of uninitialized memory.

These issues can potentially open up security risks. One example is CVE discovered in `net/netfilters/x_tables.c`, used to construct tables for network addresses. This CVE found a out-of-bounds write which could have potentially led to privilege escalation or a DoS @cve_heap.

Security risks are not acceptable in a system as widely used as Linux. But even experienced programmers cannot guarantee flawless memory management. 

Large codebases are expected to have at least 65% of their security vulnerabilities to be caused by memory unsafety @geynor. The following codebases showcase this argument.

- *Chromium*: "Around *70%* of our high severity security bugs are memory unsafety problems (that is, mistakes with C/C++ pointers). Half of those are use-after-free bugs." @chromium

- *Android*: "Use-after-free (UAF), integer overflows, and out of bounds (OOB) reads/writes comprise *90%* of vulnerabilities with OOB being the most common." @android

- *Microsoft*: "*\~70%* of the vulnerabilities Microsoft assigns a CVE each year continue to be memory safety issues" @microsoft

- *Apple*: iOS 12 with *66.3%*, macOS 10.14 with *88.2%* @apple

= Rust Programming Language <rust>

Rust is a low-level programming language created in 2006, officially sponsored by Firefox in 2009, and had its first stable release in 2012 @side_project.

It encourages or even forces specific architectural decisions. Every decision gives the compiler information about the program. The ownership model (see @ownership) and trait system (see @traits) give the compiler enough information to statically verify the memory safety and thread safety of the program respectively.

== Memory Safety with the Ownership Model <ownership>

The ownership model is a set of rules and expectations that determine how memory must be used @rust_book.

1. Data always has a single _owner_ responsible for dropping or freeing the value when the owner goes out of scope.
  
2. Passing a value to a function would transfer ownership. You can have the function borrow the value instead, by using one of two types of references, similar to smart pointers in C++
    - Shared reference `&x`, "read-only"
    - Mutable reference `&mut x`, "write"
  Rust allows either many shared references, _or_ only a single mutable reference.

The ownership of data makes it clear when exactly data is dropped. Now the compiler can statically analyze the _lifetime_ of almost all data. A lifetime is a construct the compiler uses to find the scope in which references to specific data are valid. These lifetimes are usually inferred and do not have to be written explicitly, but some ambiguous cases require explicit lifetime annotation.

One example is a data structure which contains a reference to other data. The programmer must ensure the referenced data is not dropped while another struct holds a reference to it. 

All references must point to valid data. If a reference is used outside it is valid lifetime, it will be marked by the compiler and fail to compile. This eliminates use-after-free bugs, double-free bugs, and use of uninitialized memory. The compiler guarantees the memory safety of all code following the ownership model.

The ownership model makes certain inherently memory-unsafe concepts unpresentable, or at the very least very unintuitive to represent. One such example are linked lists @linked_lists. 

// Rust also defines a set of data structures in its standard library that are based on the ownership model.
// - `Box<T>`, for heap allocations. Ownership makes it obvious to see when memory can be freed safely.
// - `Rc<T>` and `Arc<T>`, (#[*A*]tomically) #[*R*]eference-#[*C*]ounted values for shared ownership
// - `Send` and `Sync` traits, to mark types with specific thread safety properties

== The `unsafe` keyword

The Rust compiler can ensure that all code following the ownership model is memory safe. However, the ownership is not flexible enough in some cases. It cannot reason about (memory safe) code that falls outside the ownership model, even if it is possible to prove its safety with outside information. Code like that can be marked `unsafe`, which means the responsibility falls on the programmer to ensure a safe implementation.

The purpose of `unsafe` is not to erase the boundary between safe and unsafe code, but to extend the scope of safe code instead. A safe interface can use unsafe techniques internally. Keeping `unsafe` in a limited scope makes it easier to reason about safety. It is convention to accompany unsafe code with a `// SAFETY` comment and marked by the Rust's linter Clippy if not provided @clippy_unsafe_safety. If a memory bug is encountered, it can be guaranteed to originate from an unsafe block.

A structure like `Mutex<T>`, which allows interior mutability (mutate a value `T` with just a `&Mutex<T>`) across multiple threads cannot be implemented in the ownership model, but an unsafe implementation with a safe interface exists in the standard library.

// == Type System

// Rust's type system is one of the ways the compiler can ensure runtime safety. It takes a lot of concepts from functional programming languages like Haskell.

// === Enums

// #figure(
//   caption: [Rust example showing how an enum could differentiate between IPv4 and IPv6],
// )[
//   ```rs
// enum IpAddr {
//     V4(u8, u8, u8, u8),
//     V6(String),
// }

// let home = IpAddr::V4(127, 0, 0, 1);
//   ```
// ]

// Rust enums are "algebraic data types". Every variant of an enum can contain other values with different data types. C enums are closer to defining a list of constants. Rust enums are closer to a tagged union.

// #figure(
//   caption: [Rust definition of `Option<T>`, the type to represent optional/nullable values.],
// )[
//   ```rs
// enum Option<T> {
//   Some(T),
//   None
// }
//   ```
// ]<option_code>

// Concepts like `null` and `Exceptions` or error codes are replaced with Rust enums. Optional values, like a lookup in a `HashMap<T>`, are represented by `Option<T>` (see @option_code). Fallible operations, like file system operations, are represented by `Result<T, E>`. The type signature shows every edge case and fallible operation explicitly. This makes error handling more direct. They force the developer to decide how to deal with each case. One option is to `match` directly on the value (similar to how a `switch` statement works) and decide for each branch individually. Another option is calling `.unwrap()` to assume the value is present and to crash the program at runtime if it isn't. There is special syntax for dealing with enums, like `if let =` or the `?` operator.

== Thread Safety with Traits <traits>

All types can have traits. Traits decide whether a type fulfills a specific property. Traits can require specific function implementations, like implementing a Java interface. They can also _mark_ that a type has a specific property.

One example of a marker trait is the `Send` trait. It signifies that a value is safe to be _sent_ between threads. The ownership of a value is transferred. This trait is automatically added to every type that only consists of types with `Send`. 

Another marker trait is the `Sync` trait. It signifies that a value is safe to be _shared_ between threads. In other words, a reference `&T` of a value is safe to be sent between threads. The ownership of the value is not transferred. Most values implement both `Send` and `Sync`. There are a few exceptions which do not implement these traits.

The `Rc` type (#box[*r*]eference-#box[*c*]ounted) implements shared ownership for heap-allocated values. It counts the number of references to the allocated data and frees it when the reference count is zero. `Rc` does _not_ implement `Send` and `Sync`. Multiple threads reading or writing the reference count at the same time can lead to data races, falsifying the reference count. 

The compiler checks whether values sent or shared between threads implement `Send` and `Sync` respectively at compile time. If they do not, the program will fail to compile. The `Arc` type (#box[*a*]tomically #box[*r*]eference-#box[*c*]ounted) exists for reference counting across multiple threads. The reference count is updated atomically, making it safe to send and share the `Arc` across threads.

The two marker traits are usually automatically inferred. Adding them to a type that does not already have them cannot be done in safe Rust, `unsafe` must be used. It means the developer holds the responsibility to ensure a safe application of the trait, using outside information. The information used to reason the validity of the traits for a type should be expressed explicitly with a #box[`// SAFETY:`] comment. @page_code later shows an example in the Linux kernel.

Knowing that the compiler can catch data race bugs gives developers the confidence to implement concurrency. The Rust book calls this "fearless concurrency" #box[#cite(<rust_book>, supplement: [Chapter 16])]. A major example is Firefox's Stylo, a rewrite of Firefox's CSS engine. It uses Rust's thread safety guarantees to add concurrency safely and speeds up computation @stylo.

// === Example: `pcap` Capture

// It is also possible to add state semantics to the type system. Following example from `pcap` (network packet capture) how it's impossible to misuse `Capture`.

// - A `Capture` can either be active or inactive.
// - Calling `.open()` on `Capture<Inactive>` creates a `Capture<Active>`

// ```rs
// let device = Device::lookup().unwrap();
// // Capture<Inactive>
// let cap_inactive = Capture::from_device(device)
//                             .unwrap(); 
// // Capture<Active>
// let cap_active = cap.open().unwrap();
// // ! Fails to compile !
// let cap_broken = cap.open().unwrap();
// ```

// #todo[formatting]

== Foreign Function Interface <ffi>

A Foreign Function Interface (FFI) creates an interface for code written in a different programming language to be used or called.

// Rust uses LLVM as a codegen backend. This results in binaries compatible with the C ABI. 
The Linux Kernel consists mostly of C code (see @linux_loc). Any ideal Rust support must make it possible for both languages to use each other's code. Rust can create an interface that calls into C code by using `unsafe extern "C"`. Rust can expose an interface callable by C code by using `pub extern "C"`.

#figure(
  caption: [Example code for Rust code that calls into external C code],
  placement: none
)[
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

The compiler cannot reason about external code, so all FFI must be marked `unsafe`.

There are tools to automatically generate FFI. The tool #link("https://github.com/rust-lang/rust-bindgen")[`bindgen`] takes C code as input and outputs generated Rust interfaces for the C code. `bindgen` is discussed more thoroughly in @bindings.

= Linux Kernel

The Linux kernel is an operating system kernel and is mainly written in C and Assembly, low-level languages that require the developer to manage memory manually. It allows for very granular control of code, but can also lead to bugs outlined in @memory_safety. This is where Rust comes into consideration.

/*
The kernel builds the foundation of an operating system. Operating systems using the Linux kernel belong to the Linux family of operating systems. Notable Linux operating systems include Ubuntu and Arch. Android uses a modified version of the Linux kernel. 

The Linux kernel is free and open source. This makes it open to contributions from the community. It is one of the reasons why the Linux kernel is a popular kernel choice. Contributions are handled using the mailing list. 

Linux is mainly written in C and assembly, low-level languages that require the developer to manage memory manually. It allows for very granular control of code, but can also lead to bugs outlined in @memory_safety. This is where Rust comes into consideration.

*/

Rust is not the only low-level language to be discussed for the Linux kernel. The most relevant discussion for introducing a new low-level language to Linux is about C++. However, Linus Torvalds, the main developer of Linux, heavily disagrees with C++ in the Linux kernel. He argues that C++ leads to bad design choices with inefficient abstractions. He also argues that writing good C++ code requires limiting the set of features to the ones available in C @linus_cpp. C++ was dismissed as a potential language for the kernel.

The notion of adding another language to the Linux kernel changed with Rust. Linus expressed excitement for Rust's features named in @rust. He wanted to try Rust as an experiment and allowed the creation of the "Rust for Linux" project. He says there are real technical reasons to have Rust in the kernel @claburn.

== The "Rust for Linux" Project

// #figure(
//   caption: [Logo of Rust for Linux @r4l],
//   placement: none,
//   image("assets/r4l/Rust_for_Linux_logo.svg")
// )

#quote(attribution: [Rust for Linux @r4l])["Rust for Linux is the project adding support for the Rust language to the Linux kernel"] 

The Rust for Linux project started in 2020. It currently consists of 10 maintainers @kernelmnt. The project is responsible for dealing with the roadblocks outlined in @roadblocks. The main goal of Rust for Linux is allow kernel drivers written in Rust, there are no plans to have Rust code in the core kernel code. @corbet2

== Roadblocks of Rust in Linux <roadblocks>

Rust integration is not seamless and presents new challenges. The kernel must accommodate multiple programming languages in the codebase and integrate them into the build pipeline. The programming-paradigm differences between Rust and C, like exact modeling of types in Rust, must be discussed in a case-by-case basis. New social infrastructure must be constructed.

All of these roadblocks must be addressed before Rust support can be considered.

=== Multi-language Codebase

Maintaining a multi-language codebase is difficult. Not all maintainers are familiar with Rust. They might not be willing to learn Rust, or do not have the time to do so @ojeda. Some maintainers even reject the idea of Rust in the kernel. Rust support and maintenance requires a new set of maintainers who know both Rust and Linux.


Maintainers need to implement a new toolchain that can integrate Rust and interface with the existing C codebase. Maintainers have to agree on new dependencies and their versions for Rust support.

=== Exact Modeling

All C interfaces must be modeled _exactly_ in the Rust interface. This includes semantics about the lifetime of memory, but also user-specified, high level guarantees. These are not necessarily well documented. Poor architecture, especially in older code, makes it unintuitive or even impossible to create a safe Rust implementation. Cases like this must be solved by clarifying those semantics by communicating with the C maintainers or changing the C code itself. There have been disagreements about how those matters should be resolved.

One example is the DRM (direct rendering manager) scheduler discourse @corbet. The GPU handles jobs, which are programs that run on the GPU. Jobs can have dependencies between each other, where one job needs to run before another. The scheduler is responsible for ordering and timing jobs for the GPU. One of the talking points was the situation when the scheduler is freed while jobs are still pending or running @corbet. Can jobs be freed safely, or do they need to be left dangling? The code at the time did neither, it just crashed. This was not documented and required discussion. A patch to clean up the jobs in that situation was submitted. The patch was rejected with the reasoning that that case shouldn't happen in the first place @koenig.

=== Policies and Organization

Rust support in Linux is a large commitment. It requires a lot of social infrastructure. Maintainers must compose documentation, enact new policies and manage a new community. Maintainers need to create new example code and example drivers. But most of the organization is social.

One of the concerns is a change to a C API breaking the Rust interface. These changes can be updates to function signatures. This means the Rust function signature needs to be updated. The changes can also be changes to semantics or usage of the code. These semantics are encoded in Rust in code. It requires updates to the Rust side, even though the C code itself didn't change. Is a change that breaks a build with Rust enabled allowed? Who should be responsible if it breaks? Should the C maintainer or the Rust maintainer fix the Rust side?

#quote(attribution: [Rust for Linux Documentation @r4l_policy])[
  However, exceptionally, for Rust, a subsystem may allow to temporarily break Rust code. The intention is to facilitate friendly adoption of Rust in a subsystem without introducing a burden to existing maintainers who may be working on urgent fixes for the C side. The breakage should nevertheless be fixed as soon as possible, ideally before the breakage reaches Linus.
]

Another new policy is about "Rust reference drivers". It is not allowed to have duplicated drivers. It is also not allowed to have drivers with no expected users. These policies were made to prevent bloating the Linux kernel with redundant drivers. However, there are good reasons to allow Rust to break these policies. This is where the "Rust reference drivers" policy comes in. It allows maintainers who are open to experiment with Rust to write a driver they are already familiar with and designate it as a reference driver. Adding initial Rust drivers will increase the expected number of users @r4l_ref.

== Rust Support

"Rust support" means setting up the toolchain and infrastructure to create Rust bindings for existing Linux kernel components. The first Rust support was added in December 2022 (Linux 6.1).

=== Toolchain <toolchain>

Rust projects are usually managed by `cargo`. Cargo is responsible for managing packages (dependencies), compiling and running your code. It can also download missing packages, run build scripts and upload a user's code to Rust's package registry. The Rust compiler `rustc` is most commonly invoked by Cargo, rather than invoked manually.

The Linux kernel does _not_ use Cargo. The build process of the Linux kernel is managed by `make` and the corresponding `Makefile`. The invocations Cargo would usually do are performed by the `make` building process instead. The building process integrates Rust in following order:
+ `rustdoc` generates Rust documentation. It parses the Rust source code for documentation comments and generates HTML documents. Documentation comments start with a triple forward slash. The documentation is available online @linux_rust_doc.
+ `bindgen` generates FFI bindings for C code (see @ffi and @bindings)
+ `rustc` compiles Rust source code.

The Linux kernel also uses `make` as a configuration and script system. Rust support added following scripts:
- `make rustavailable` verifies the necessary dependencies for Rust support
- The configuration has Rust-related settings under `Config -> Kernel Hacking -> Rust Hacking`.
- `make rusttest` runs documentation tests. Documentation can contain example code, which is compiled and checked for errors. The example code also serves as extra unit tests. This prevents code in documentation from being outdated.

The toolchain also includes support for development related tools.
- `clippy` lints code to catch common mistakes
- `rustfmt` formats code to a uniform style standard

=== Rust bindings <bindings>

The FFI (see @ffi) to interface with the C code is generated with #link("https://github.com/rust-lang/rust-bindgen")[`bindgen`]. `bindgen` takes C code as input and outputs generated Rust interfaces for the C code.

`bindgen` is intended to be run before every compilation of a Rust program. Cargo provides a build script with the `build.rs` in a project's root directory. `build.rs` calls `bindgen` and generates the bindings. However, the Linux kernel does not use Cargo. Instead, the `make` building process calls `bindgen` as outlined in @toolchain.

The generated Rust source code is not intended to be committed to version control systems. As such, the Rust directory's `.gitignore` contains all generated files.

The generated bindings are marked `unsafe` and cannot be used in safe Rust code. Maintainers create wrappers around the bindings and encode any invariants or assumptions. Any C language item therefore has two Rust equivalents, the `bindgen`-generated interface, and a manually written wrapper around the `bindgen`-generated interface that can be used in safe Rust and follows Rust idioms and conventions.

#figure(
  caption: [Snippet of `rust/kernel/page.rs` from Linux 6.15.4 source code],
  placement: auto,
)[
```rs
/// A pointer to a page that owns the page allocation.
///
/// # Invariants
///
/// The pointer is valid, and has ownership over the page.
pub struct Page {
  page: NonNull<bindings::page>,
}

// SAFETY: Pages have no logic that relies on
// them staying on a given thread, so moving
// them across threads is safe.
unsafe impl Send for Page {}

// SAFETY: Pages have no logic that relies on
// them not being accessed concurrently, so
// accessing them concurrently is safe.
unsafe impl Sync for Page {}

impl Page {
  /// Allocates a new page
  /// [...]
  pub fn alloc_page(flags: Flags) 
          -> Result<Self, AllocError>
  {
    // SAFETY: [...]
    let page = unsafe {
      bindings::alloc_pages(flags.as_raw(), 0)
    };
    
    let page = NonNull::new(page)
                .ok_or(AllocError)?;
                
    // INVARIANT: [...]
    Ok(Self { page })
  }

  // [...]
}
```
]<page_code>

One example of a wrapper is @page_code. It shows the safe Rust wrapper for the `page` struct. The `page` struct is defined in `include/linux/mm_types.h` in the Linux kernel. The Rust wrapper defines a Rust `struct Page` that wraps the generated `bindings::page`. The wrapper implements the function `Page::alloc_page` by wrapping the unsafe function `bindings::alloc_pages`.
All invariants are documented. Every usage of `unsafe` is accompanied by a `// SAFETY:` comment. This allows the wrapper to implement the `Send` and `Sync` traits (see @traits). The result is an interface for `Page` that does not require users of the interface to use unsafe.


=== Custom `std` implementations

The Rust Standard Library provides minimal abstractions for useful structures, including collections, the `Option<T>` type, macros, I/O and multithreading, and more @std_doc. 

Most of the standard library requires an allocator, which in turn requires `libc`. `libc` is the standard library for C and works in user-space. This does not work for Rust kernel-space code. Therefore, Rust support includes custom ports or implementations for a subset of `std`:
- `alloc.rs`, replicating the kernel memory allocation infrastructure
- `sync.rs`, porting a subset of synchronization primitives from `std::sync`
- `time.rs`, porting time types with a similar API to Rust's `std::time`, but using the `ktime_t` number type that C uses internally instead of the u64 `std::time` uses

=== Remaining Issues of Rust Support

There are two major issues still present in the current state of Rust support.

The first major issue is Rust support still relies on unstable features in the Rust compiler @r4l_unstable. An unstable feature may change in future versions and break backwards compatibility. These features must be opted into. Rust support currently uses 

The second major issue is the supported codegen backends for Rust @ojeda2025. The most common compiler choices include GCC and Clang/LLVM. GCC supports more architectures than LLVM @ojeda2025. The default choice for the Linux kernel is GCC. However, Rust only supports LLVM at the current time, which conflicts with the default choice of GCC in the Linux Kernel. Compiling the Linux kernel with Rust support enabled requires using the LLVM backend. The lack of GCC support is one of the major obstacles to a wider acceptance of Rust in Linux @ojeda2025.

GCC support is worked on in two different ways.
- The #link("https://github.com/rust-lang/rustc_codegen_gcc")[`rustc_cocdegen_gcc`] project aims to add GCC codegen to `rustc`, specifically extending the feature set of `rustc`.
- On the other hand, #link("https://github.com/Rust-GCC/gccrs")[`gccrs`] aims to add Rust language support to GCC, specifically extending the feature set of GCC.
Both projects are currently work in progress and are not ready to be used in production.

== Rust Components in the Linux Kernel

This section looks at the actual Rust components in the Linux kernel. @linux_loc shows the number of files and lines of code separated by programming language. There are 20179 lines of Rust code across 130 files in the Linux kernel 6.15.4 source code.

#figure(
  caption: [Output of `tokei --type="C,C Header,Makefile,Perl,Python,Shell,Rust"` on Linux 6.15.4 source code],
  placement: none,
  table(
    columns:3,
    align: (left,right,right),
    table.header[*Language*][*Files*][*Lines*],
    [C],                   [35284],     [25096570],  
    [C Header],            [25712],     [10208218],  
    [Makefile],             [3082],        [81918],  
    [Perl],                   [60],        [42748],  
    [Python],                [295],        [88119],  
    [Shell],                 [986],       [189445],  
    [Rust]        ,          [130],        [20179],
    [|- Markdown] ,          [115],         [9797],
    [(Total)]     ,             [],         [29976]
  )
)<linux_loc>

Most of the Rust code lives in the `rust` directory. It includes part of the building process and the Rust wrappers around the C interfaces. The rest of the Rust code exists mostly in form of implemented drivers, listed in order of implementation:

- The Null Block driver is the very first "driver" to be implemented in Rust. The driver emulates a block device and is used for testing or benchmarking. The driver is small, simple and is not used in production environments @r4l_nbd. "41% of fixes merged for the C null block driver are fixes for memory safety issues." @r4l_nbd.

- The DRM Panic QR code generator, which is not actually a driver. It is responsible for generating a QR code of a panic trace, in case the DRM crashes at runtime. There are no dependencies on the QR code generator. Memory safety is very important in any panic handler context. This makes it a good target for using Rust @r4l_qr.

- The ASIX PHY Driver marks the first _actual_ Rust driver to be merged into the Linux kernel. It deals with network communication between the operating system and ASIX AX887xx chips. It was released in Linux 6.8. It is used as a Rust reference driver. @r4l_asix

- The AMCC QT2025 PHY Driver deals with network communication between the operating system and the QT2025 device made by the Applied Micro Circuits Corporation (AMCC).

- The Nova GPU Driver is a driver for Nvidia GPUs and intended to replace Nouveau, which is currently the driver in Linux. It is currently still in development, focused on creating Rust bindings for relevant subsystems.

= Conclusion

While Rust is still facing some roadblocks and opposition from the community, many are optimistic about the future of Rust in the Linux kernel @ojeda2025. 

// == Other Kernel-related Rust projects

// #todo[
// - Android #link("https://android.googlesource.com/kernel/common/+/refs/heads/android16-6.12/drivers/staging/android/ashmem_rust.rs")[`ashmem`] _(Anonymous Shared Memory Subsystem for Android)_, a new memory allocator
// - #link("https://nouveau.freedesktop.org/")[nouveau], a driver for NVIDIA graphics cards
// - Asahi Lina's #link("https://asahilinux.org/2022/11/tales-of-the-m1-gpu/")[Apple AGX GPU driver]
//     // - drm_sched, which there were disagreements about and resulted in lina writing her own scheduler
//     // - On indefinite hiatus
// - #link("https://en.wikipedia.org/wiki/RedoxOS")[RedoxOS], a OS written in Rust with its own microkernel
// ]

