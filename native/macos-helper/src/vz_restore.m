#import <Foundation/Foundation.h>
#import <Virtualization/Virtualization.h>
#include <dispatch/dispatch.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

#define DAO_NSEC_PER_MIN (60ull * NSEC_PER_SEC)

typedef struct daomaivm_vz_handle {
    VZVirtualMachine *__strong vm;
    dispatch_queue_t queue;
} daomaivm_vz_handle;

static void set_error(char *buffer, size_t length, NSString *message) {
    if (buffer == NULL || length == 0) return;
    const char *text = message.UTF8String ?: "native restore validation failed";
    snprintf(buffer, length, "%s", text);
}

int daomaivm_vz_is_supported(void) {
    @autoreleasepool {
        return VZVirtualMachine.isSupported ? 1 : 0;
    }
}

int daomaivm_vz_restore_validate(const char *restore_path,
                                 uint32_t requested_cpus,
                                 uint64_t requested_memory,
                                 char *error_buffer,
                                 size_t error_length) {
    @autoreleasepool {
        if (!VZVirtualMachine.isSupported) {
            set_error(error_buffer, error_length, @"Virtualization.framework is unavailable");
            return 2;
        }
        if (restore_path == NULL || restore_path[0] == '\0') {
            set_error(error_buffer, error_length, @"restore path is empty");
            return 3;
        }

        NSString *path = [NSString stringWithUTF8String:restore_path];
        if (path == nil) {
            set_error(error_buffer, error_length, @"restore path is not UTF-8");
            return 4;
        }
        NSURL *url = [NSURL fileURLWithPath:path isDirectory:NO];
        if (![url checkResourceIsReachableAndReturnError:NULL]) {
            set_error(error_buffer, error_length, @"restore image is not reachable");
            return 5;
        }

        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        __block VZMacOSRestoreImage *restore_image = nil;
        __block NSError *load_error = nil;
        [VZMacOSRestoreImage loadFileURL:url completionHandler:^(VZMacOSRestoreImage *image, NSError *error) {
            restore_image = image;
            load_error = error;
            dispatch_semaphore_signal(done);
        }];
        // Loading a local IPSW is asynchronous. The timeout prevents a malformed
        // image or framework failure from hanging the DaoMaiVM control process.
        dispatch_time_t deadline = dispatch_time(DISPATCH_TIME_NOW, 10 * DAO_NSEC_PER_MIN);
        if (dispatch_semaphore_wait(done, deadline) != 0) {
            set_error(error_buffer, error_length, @"timed out loading restore image");
            return 6;
        }
        if (restore_image == nil) {
            set_error(error_buffer, error_length, load_error.localizedDescription);
            return 7;
        }
        VZMacOSConfigurationRequirements *requirements = restore_image.mostFeaturefulSupportedConfiguration;
        if (requirements == nil) {
            set_error(error_buffer, error_length, @"restore image has no supported Apple Silicon configuration");
            return 8;
        }

        NSUInteger cpus = requested_cpus == 0 ? requirements.minimumSupportedCPUCount : requested_cpus;
        uint64_t memory = requested_memory == 0 ? requirements.minimumSupportedMemorySize : requested_memory;
        if (cpus < requirements.minimumSupportedCPUCount) cpus = requirements.minimumSupportedCPUCount;
        if (memory < requirements.minimumSupportedMemorySize) memory = requirements.minimumSupportedMemorySize;

        VZVirtualMachineConfiguration *configuration = [[VZVirtualMachineConfiguration alloc] init];
        configuration.CPUCount = cpus;
        configuration.memorySize = memory;
        configuration.bootLoader = [[VZMacOSBootLoader alloc] init];
        VZMacPlatformConfiguration *platform = [[VZMacPlatformConfiguration alloc] init];
        platform.hardwareModel = requirements.hardwareModel;
        configuration.platform = platform;

        NSError *validation_error = nil;
        if (![configuration validateWithError:&validation_error]) {
            set_error(error_buffer, error_length, validation_error.localizedDescription);
            return 9;
        }
        return 0;
    }
}

static int load_restore(NSURL *url, VZMacOSRestoreImage *__autoreleasing *result,
                        NSError *__autoreleasing *result_error) {
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block VZMacOSRestoreImage *image = nil;
    __block NSError *error = nil;
    [VZMacOSRestoreImage loadFileURL:url completionHandler:^(VZMacOSRestoreImage *candidate, NSError *candidate_error) {
        image = candidate;
        error = candidate_error;
        dispatch_semaphore_signal(done);
    }];
    if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 10 * DAO_NSEC_PER_MIN)) != 0) {
        if (result_error) *result_error = [NSError errorWithDomain:@"DaoMaiVM" code:100 userInfo:@{NSLocalizedDescriptionKey: @"timed out loading restore image"}];
        return 0;
    }
    if (result) *result = image;
    if (result_error) *result_error = error;
    return image != nil;
}

static void copy_error(char *buffer, size_t length, NSError *error, NSString *fallback) {
    set_error(buffer, length, error.localizedDescription ?: fallback);
}

static void release_handle(daomaivm_vz_handle *handle) {
    if (handle == NULL) return;
    handle->vm = nil;
    handle->queue = nil;
    free(handle);
}

int daomaivm_vz_restore_start(const char *restore_path,
                              const char *data_path,
                              const char *auxiliary_path,
                              uint32_t requested_cpus,
                              uint64_t requested_memory,
                              void **out_handle,
                              char *error_buffer,
                              size_t error_length) {
    @autoreleasepool {
        if (out_handle == NULL || restore_path == NULL || data_path == NULL || auxiliary_path == NULL) {
            set_error(error_buffer, error_length, @"restore start received an empty argument");
            return 20;
        }
        if (!VZVirtualMachine.isSupported) {
            set_error(error_buffer, error_length, @"Virtualization.framework is unavailable");
            return 21;
        }
        NSURL *restore_url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:restore_path] isDirectory:NO];
        NSURL *data_url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:data_path] isDirectory:NO];
        NSURL *aux_url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:auxiliary_path] isDirectory:NO];
        if (![data_url checkResourceIsReachableAndReturnError:NULL]) {
            set_error(error_buffer, error_length, @"data disk is not reachable");
            return 22;
        }
        // The auxiliary store is created before the first installation, so its
        // existence alone is not a reliable "installed" marker. Keep a small
        // sidecar beside the external data disk and only run Apple's installer
        // once the installation callback has completed successfully.
        NSURL *installed_url = [NSURL fileURLWithPath:
            [[NSString stringWithUTF8String:data_path] stringByAppendingString:@".daomaivm-installed"]
            isDirectory:NO];
        BOOL already_installed = [installed_url checkResourceIsReachableAndReturnError:NULL];

        VZMacOSRestoreImage *restore_image = nil;
        NSError *error = nil;
        if (!load_restore(restore_url, &restore_image, &error)) {
            copy_error(error_buffer, error_length, error, @"could not load restore image");
            return 23;
        }
        VZMacOSConfigurationRequirements *requirements = restore_image.mostFeaturefulSupportedConfiguration;
        if (requirements == nil) {
            set_error(error_buffer, error_length, @"restore image has no supported configuration");
            return 24;
        }
        NSUInteger cpus = requested_cpus == 0 ? requirements.minimumSupportedCPUCount : requested_cpus;
        uint64_t memory = requested_memory == 0 ? requirements.minimumSupportedMemorySize : requested_memory;
        if (cpus < requirements.minimumSupportedCPUCount) cpus = requirements.minimumSupportedCPUCount;
        if (memory < requirements.minimumSupportedMemorySize) memory = requirements.minimumSupportedMemorySize;

        VZMacAuxiliaryStorage *auxiliary = nil;
        if ([aux_url checkResourceIsReachableAndReturnError:NULL]) {
            // A second launch must reuse the same hardware model and machine
            // state; creating a fresh auxiliary store would make the VM
            // unbootable after the first installation.
            auxiliary = [[VZMacAuxiliaryStorage alloc] initWithContentsOfURL:aux_url];
            if (auxiliary == nil) {
                set_error(error_buffer, error_length, @"could not open existing auxiliary storage");
                return 25;
            }
        } else {
            auxiliary = [[VZMacAuxiliaryStorage alloc] initCreatingStorageAtURL:aux_url
                                                                                       hardwareModel:requirements.hardwareModel
                                                                                              options:0
                                                                                               error:&error];
        }
        if (auxiliary == nil) {
            copy_error(error_buffer, error_length, error, @"could not create auxiliary storage");
            return 26;
        }
        VZDiskImageStorageDeviceAttachment *attachment = [[VZDiskImageStorageDeviceAttachment alloc]
            initWithURL:data_url readOnly:NO error:&error];
        if (attachment == nil) {
            copy_error(error_buffer, error_length, error, @"could not attach data disk");
            return 27;
        }
        VZVirtioBlockDeviceConfiguration *block = [[VZVirtioBlockDeviceConfiguration alloc] initWithAttachment:attachment];
        VZVirtualMachineConfiguration *configuration = [[VZVirtualMachineConfiguration alloc] init];
        configuration.CPUCount = cpus;
        configuration.memorySize = memory;
        configuration.bootLoader = [[VZMacOSBootLoader alloc] init];
        VZMacPlatformConfiguration *platform = [[VZMacPlatformConfiguration alloc] init];
        platform.hardwareModel = requirements.hardwareModel;
        platform.auxiliaryStorage = auxiliary;
        configuration.platform = platform;
        configuration.storageDevices = @[block];
        if (![configuration validateWithError:&error]) {
            copy_error(error_buffer, error_length, error, @"invalid macOS virtual machine configuration");
            return 28;
        }

        daomaivm_vz_handle *handle = calloc(1, sizeof(*handle));
        if (handle == NULL) {
            set_error(error_buffer, error_length, @"out of memory creating VM handle");
            return 29;
        }
        handle->queue = dispatch_queue_create("org.daomaivm.virtualization", DISPATCH_QUEUE_SERIAL);
        handle->vm = [[VZVirtualMachine alloc] initWithConfiguration:configuration queue:handle->queue];
        if (!already_installed) {
            dispatch_semaphore_t installed = dispatch_semaphore_create(0);
            __block NSError *install_error = nil;
            VZMacOSInstaller *installer = [[VZMacOSInstaller alloc] initWithVirtualMachine:handle->vm restoreImageURL:restore_url];
            dispatch_async(handle->queue, ^{
                [installer installWithCompletionHandler:^(NSError *callback_error) {
                    install_error = callback_error;
                    dispatch_semaphore_signal(installed);
                }];
            });
            if (dispatch_semaphore_wait(installed, dispatch_time(DISPATCH_TIME_NOW, 60 * DAO_NSEC_PER_MIN)) != 0 || install_error != nil) {
                copy_error(error_buffer, error_length, install_error, @"macOS installation failed");
                release_handle(handle);
                return 30;
            }
            NSData *marker = [NSData data];
            if (![marker writeToURL:installed_url options:NSDataWritingAtomic error:&error]) {
                copy_error(error_buffer, error_length, error, @"could not persist installation marker");
                release_handle(handle);
                return 32;
            }
        }
        dispatch_semaphore_t started = dispatch_semaphore_create(0);
        __block NSError *start_error = nil;
        dispatch_async(handle->queue, ^{
            [handle->vm startWithCompletionHandler:^(NSError *callback_error) {
                start_error = callback_error;
                dispatch_semaphore_signal(started);
            }];
        });
        if (dispatch_semaphore_wait(started, dispatch_time(DISPATCH_TIME_NOW, 10 * DAO_NSEC_PER_MIN)) != 0 || start_error != nil) {
            copy_error(error_buffer, error_length, start_error, @"macOS virtual machine start failed");
            release_handle(handle);
            return 31;
        }
        *out_handle = handle;
        return 0;
    }
}

int daomaivm_vz_stop(void *opaque, char *error_buffer, size_t error_length) {
    @autoreleasepool {
        daomaivm_vz_handle *handle = (daomaivm_vz_handle *)opaque;
        if (handle == NULL || handle->vm == nil) return 0;
        dispatch_semaphore_t stopped = dispatch_semaphore_create(0);
        __block NSError *stop_error = nil;
        dispatch_async(handle->queue, ^{
            if (!handle->vm.canStop) {
                dispatch_semaphore_signal(stopped);
                return;
            }
            [handle->vm stopWithCompletionHandler:^(NSError *callback_error) {
                stop_error = callback_error;
                dispatch_semaphore_signal(stopped);
            }];
        });
        if (dispatch_semaphore_wait(stopped, dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_SEC)) != 0 || stop_error != nil) {
            copy_error(error_buffer, error_length, stop_error, @"macOS virtual machine stop failed");
            return 31;
        }
        return 0;
    }
}

void daomaivm_vz_release(void *opaque) {
    release_handle((daomaivm_vz_handle *)opaque);
}
