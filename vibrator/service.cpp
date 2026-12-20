/*
 * SPDX-FileCopyrightText: 2026 AOSPA vermeer device tree authors
 * SPDX-License-Identifier: Apache-2.0
 */

#define LOG_TAG "vibrator.vermeer-proxy"

#include <aidl/android/hardware/vibrator/BnVibrator.h>
#include <android-base/logging.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>

#include <mutex>

using ::aidl::android::hardware::vibrator::BnVibrator;
using ::aidl::android::hardware::vibrator::CompositeEffect;
using ::aidl::android::hardware::vibrator::CompositePrimitive;
using ::aidl::android::hardware::vibrator::Effect;
using ::aidl::android::hardware::vibrator::EffectStrength;
using ::aidl::android::hardware::vibrator::IVibrator;
using ::aidl::android::hardware::vibrator::IVibratorCallback;
using ::ndk::ScopedAStatus;

namespace {

const std::string kTarget = std::string(IVibrator::descriptor) + "/vibratorfeature";
const std::string kInstance = std::string(IVibrator::descriptor) + "/default";

// Forwards IVibrator/default to the stock IVibrator/vibratorfeature instance.
// The target is looked up lazily and dropped when it dies, so a restart of
// the stock service is picked up on the next call.
class VibratorProxy : public BnVibrator {
  public:
    VibratorProxy() : mDeathRecipient(AIBinder_DeathRecipient_new(&VibratorProxy::onDied)) {}

    ScopedAStatus getCapabilities(int32_t* ret) override {
        return call([&](auto& v) { return v->getCapabilities(ret); });
    }
    ScopedAStatus off() override {
        return call([&](auto& v) { return v->off(); });
    }
    ScopedAStatus on(int32_t timeoutMs, const std::shared_ptr<IVibratorCallback>& cb) override {
        return call([&](auto& v) { return v->on(timeoutMs, cb); });
    }
    ScopedAStatus perform(Effect effect, EffectStrength strength,
                          const std::shared_ptr<IVibratorCallback>& cb, int32_t* ret) override {
        return call([&](auto& v) { return v->perform(effect, strength, cb, ret); });
    }
    ScopedAStatus getSupportedEffects(std::vector<Effect>* ret) override {
        return call([&](auto& v) { return v->getSupportedEffects(ret); });
    }
    ScopedAStatus setAmplitude(float amplitude) override {
        return call([&](auto& v) { return v->setAmplitude(amplitude); });
    }
    ScopedAStatus setExternalControl(bool enabled) override {
        return call([&](auto& v) { return v->setExternalControl(enabled); });
    }
    ScopedAStatus getCompositionDelayMax(int32_t* ret) override {
        return call([&](auto& v) { return v->getCompositionDelayMax(ret); });
    }
    ScopedAStatus getCompositionSizeMax(int32_t* ret) override {
        return call([&](auto& v) { return v->getCompositionSizeMax(ret); });
    }
    ScopedAStatus getSupportedPrimitives(std::vector<CompositePrimitive>* ret) override {
        return call([&](auto& v) { return v->getSupportedPrimitives(ret); });
    }
    ScopedAStatus getPrimitiveDuration(CompositePrimitive primitive, int32_t* ret) override {
        return call([&](auto& v) { return v->getPrimitiveDuration(primitive, ret); });
    }
    ScopedAStatus compose(const std::vector<CompositeEffect>& composite,
                          const std::shared_ptr<IVibratorCallback>& cb) override {
        return call([&](auto& v) { return v->compose(composite, cb); });
    }
    ScopedAStatus getSupportedAlwaysOnEffects(std::vector<Effect>* ret) override {
        return call([&](auto& v) { return v->getSupportedAlwaysOnEffects(ret); });
    }
    ScopedAStatus alwaysOnEnable(int32_t id, Effect effect, EffectStrength strength) override {
        return call([&](auto& v) { return v->alwaysOnEnable(id, effect, strength); });
    }
    ScopedAStatus alwaysOnDisable(int32_t id) override {
        return call([&](auto& v) { return v->alwaysOnDisable(id); });
    }

  private:
    template <typename F>
    ScopedAStatus call(F&& f) {
        std::shared_ptr<IVibrator> target = getTarget();
        if (!target) {
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_STATE);
        }
        return f(target);
    }

    std::shared_ptr<IVibrator> getTarget() {
        std::lock_guard<std::mutex> lock(mLock);
        if (!mTarget) {
            ndk::SpAIBinder binder(AServiceManager_waitForService(kTarget.c_str()));
            mTarget = IVibrator::fromBinder(binder);
            if (!mTarget) {
                LOG(ERROR) << "Cannot get " << kTarget;
                return nullptr;
            }
            AIBinder_linkToDeath(binder.get(), mDeathRecipient.get(), this);
        }
        return mTarget;
    }

    static void onDied(void* cookie) {
        auto* self = static_cast<VibratorProxy*>(cookie);
        LOG(WARNING) << kTarget << " died";
        std::lock_guard<std::mutex> lock(self->mLock);
        self->mTarget.reset();
    }

    std::mutex mLock;
    std::shared_ptr<IVibrator> mTarget;
    ndk::ScopedAIBinder_DeathRecipient mDeathRecipient;
};

}  // namespace

int main() {
    ABinderProcess_setThreadPoolMaxThreadCount(4);
    ABinderProcess_startThreadPool();
    auto proxy = ndk::SharedRefBase::make<VibratorProxy>();
    binder_status_t status =
            AServiceManager_addService(proxy->asBinder().get(), kInstance.c_str());
    CHECK_EQ(status, STATUS_OK) << "Failed to register " << kInstance;
    LOG(INFO) << "Forwarding " << kInstance << " to " << kTarget;
    ABinderProcess_joinThreadPool();
    return EXIT_FAILURE;  // should not reach
}
