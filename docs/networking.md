# Networking contract

New workspace profiles allocate the first unused localhost TCP port starting at
`22022` and forward it to guest TCP `22` (SSH):

```text
127.0.0.1:22022 -> guest:22
```

The allocator is deterministic and workspace-scoped. Closing a tab releases its
port, so repeated VM creation does not exhaust the allocation list. The selected backend gets
the forwarding through an argv element such as:

```text
-nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:22022-:22
```

The default is localhost-only. Bridge/TAP mode and guest-specific Android ADB
forwarding remain explicit profile capabilities; they must not silently expose
a VM on the LAN. SSH/ADB command plans are built as argument vectors by
`control/console.tg` and are safe to pass to `tigr_process`.

Profiles support three explicit network modes:

- `nat`: user-mode networking with localhost forwards;
- `none`: no guest network device;
- `lan`: bridge mode through the validated `network_interface` name.

LAN mode never silently falls back to NAT. The host must provide the named
bridge/interface, and each platform adapter remains responsible for its
permissions.

MCP also exposes a non-mutating `vm_storage_plan` tool. It returns the shared
readonly system image, private data path, requested size and data format so an
AI controller can confirm storage intent before a separate clone/create action.
`vm_describe` also returns every validated forward with protocol, bind address,
host port and guest port, so an AI client does not need to infer SSH/ADB ports.
On Windows, `vm_data_create` executes the configured create action only for a
stopped VM and refuses an existing data file. The Darwin companion also
creates bounded raw data files through its native filesystem adapter;
raw resize and full raw clone are also available through that adapter. `vm_clone`
additionally creates a stopped profile, assigns
a fresh localhost port/QMP path, copies or creates its private data disk, and
persists the workspace; it never duplicates the shared system image.
The companion loads the full workspace registry before saving, so unrelated
VM profiles are preserved during a clone.
Clone mode accepts `full` or `cow`; COW requires a detected image utility and
an existing source data disk, otherwise the request fails without relabeling a
full copy as an overlay.
For MCP safety, a clone target must remain in the same storage directory as
the source data disk and may not contain parent traversal; the AI can choose a
new filename and size but cannot turn cloning into an arbitrary host-file
write.
`vm_data_resize` resizes an existing raw private data disk only while its VM is
stopped, then updates the persisted `data_size_mb`. Raw resize/clone is
grow-only: shrinking is rejected because the control plane cannot prove that a
guest filesystem has no live data beyond the requested boundary. The current Windows
runtime also grows COW disks through the typed image adapter; COW shrinking is
rejected to protect existing data. Other formats remain unsupported.
Windows and Linux MCP expose `vm_network_set` for stopped VMs; they accept only
`nat`, `lan` or `none`, validate the selected interface against the live host
interface list, and persist the change. A stale or manually supplied interface
name is rejected before the profile is mutated. The macOS companion applies the
same membership check through its bounded Darwin interface adapter.
The macOS companion exposes the same `vm_network_interfaces` discovery tool;
its bounded Darwin adapter reads the host's fixed `ifconfig -l` query, so the UI
or AI can present real interface names before selecting LAN mode. Native macOS
runtime execution remains a separate host smoke gate.
