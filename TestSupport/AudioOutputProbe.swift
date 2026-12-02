import AudioToolbox
import Foundation

enum AudioOutputProbe {
    static func status() -> OSStatus {
        var format = AudioStreamBasicDescription(
            mSampleRate: 16_000,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
            mBytesPerPacket: 2,
            mFramesPerPacket: 1,
            mBytesPerFrame: 2,
            mChannelsPerFrame: 1,
            mBitsPerChannel: 16,
            mReserved: 0
        )
        var queue: AudioQueueRef?
        let created = AudioQueueNewOutput(&format, { _, _, _ in }, nil, nil, nil, 0, &queue)
        guard created == noErr, let queue else { return created }
        defer { AudioQueueDispose(queue, true) }

        let bytes: UInt32 = 4096
        var buffer: AudioQueueBufferRef?
        let allocated = AudioQueueAllocateBuffer(queue, bytes, &buffer)
        guard allocated == noErr, let buffer else { return allocated }
        memset(buffer.pointee.mAudioData, 0, Int(bytes))
        buffer.pointee.mAudioDataByteSize = bytes

        let enqueued = AudioQueueEnqueueBuffer(queue, buffer, 0, nil)
        guard enqueued == noErr else { return enqueued }
        return AudioQueuePrime(queue, 0, nil)
    }

    static var deviceUnavailable: Bool { status() == kAudioQueueErr_InvalidDevice }
}
