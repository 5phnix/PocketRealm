#import "MKXPZBridge.h"
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES2/gl.h>
#import <objc/runtime.h>
#import <string.h>
#include <exception>
#include <unistd.h>
#include <fcntl.h>

extern "C" void zrpg_engine_log(const char *msg);
static void mkxp_log(NSString *msg) {
    NSLog(@"%@", msg);
    zrpg_engine_log(msg.UTF8String);
}

#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
#include <SDL.h>
extern "C" int mkxpz_main(int argc, char *argv[]);

static UIWindow *gMKXPZExitOverlayWindow = nil;
static BOOL gMKXPZWindowAttached = NO;

@interface ZRPGMKXPZExitHandler : NSObject
+ (instancetype)shared;
- (void)onExitTapped;
@end

@implementation ZRPGMKXPZExitHandler
+ (instancetype)shared {
    static ZRPGMKXPZExitHandler *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ inst = [ZRPGMKXPZExitHandler new]; });
    return inst;
}
- (void)onExitTapped {
    zrpg_mkxpz_stop();
    // Also dismiss any blocking SDL_ShowSimpleMessageBox UIAlertController
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w.rootViewController.presentedViewController) {
                [w.rootViewController.presentedViewController dismissViewControllerAnimated:NO completion:nil];
            }
        }
    }
}
@end

static UIWindowScene *zrpg_active_window_scene(void) {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
            return (UIWindowScene *)scene;
        }
    }
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            return (UIWindowScene *)scene;
        }
    }
    return nil;
}

static void zrpg_install_exit_overlay(UIWindowScene *activeScene) {
    if (!activeScene || gMKXPZExitOverlayWindow) return;
    UIWindow *overlay = [[UIWindow alloc] initWithWindowScene:activeScene];
    overlay.frame = CGRectMake(16, 56, 44, 44);
    overlay.windowLevel = UIWindowLevelAlert + 50;
    overlay.backgroundColor = [UIColor clearColor];

    UIViewController *vc = [[UIViewController alloc] init];
    vc.view.backgroundColor = [UIColor clearColor];
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.frame = CGRectMake(0, 0, 40, 40);
    btn.layer.cornerRadius = 20;
    btn.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.65];
    [btn setTitle:@"✕" forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:18];
    [btn addTarget:[ZRPGMKXPZExitHandler shared] action:@selector(onExitTapped) forControlEvents:UIControlEventTouchUpInside];
    [vc.view addSubview:btn];
    overlay.rootViewController = vc;
    overlay.hidden = NO;
    gMKXPZExitOverlayWindow = overlay;
}

@implementation UIWindow (ZRPGSDLWindowSceneFix)
- (void)zrpg_makeKeyAndVisible {
    NSString *cls = NSStringFromClass([self class]);
    if ([cls containsString:@"SDL"]) {
        UIWindowScene *activeScene = zrpg_active_window_scene();
        if (activeScene && self.windowScene != activeScene) {
            self.windowScene = activeScene;
        }
        self.windowLevel = UIWindowLevelNormal + 10;
        self.hidden = NO;
        [self zrpg_makeKeyAndVisible];
        zrpg_install_exit_overlay(activeScene);
        gMKXPZWindowAttached = YES;
        UIView *rv = self.rootViewController.view;
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] Presented %@ (frame=%@, rootView=%@, scale=%.1f) on activeScene!",
                  cls, NSStringFromCGRect(self.frame), rv ? NSStringFromCGRect(rv.bounds) : @"nil", self.contentScaleFactor]);
        return;
    }
    [self zrpg_makeKeyAndVisible];
}
@end

static void zrpg_install_sdl_window_hook(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Method orig = class_getInstanceMethod([UIWindow class], @selector(makeKeyAndVisible));
        Method swiz = class_getInstanceMethod([UIWindow class], @selector(zrpg_makeKeyAndVisible));
        if (orig && swiz) {
            method_exchangeImplementations(orig, swiz);
        }
        Method origPres = class_getInstanceMethod([EAGLContext class], @selector(presentRenderbuffer:));
        Method swizPres = class_getInstanceMethod([EAGLContext class], @selector(zrpg_presentRenderbuffer:));
        if (origPres && swizPres) {
            method_exchangeImplementations(origPres, swizPres);
        }
    });
}

@implementation EAGLContext (ZRPGPresentFix)
- (BOOL)zrpg_presentRenderbuffer:(NSUInteger)target {
    GLint curRB = 0, curFB = 0, attType = 0, attRB = 0;
    glGetIntegerv(GL_RENDERBUFFER_BINDING, &curRB);
    glGetIntegerv(GL_FRAMEBUFFER_BINDING, &curFB);
    if (curFB != 0) {
        glGetFramebufferAttachmentParameteriv(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE, &attType);
        if (attType == GL_RENDERBUFFER) {
            glGetFramebufferAttachmentParameteriv(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME, &attRB);
            if (attRB != 0 && curRB != attRB) {
                glBindRenderbuffer(GL_RENDERBUFFER, (GLuint)attRB);
            }
        }
    }
    BOOL ok = [self zrpg_presentRenderbuffer:target];
    static GLint lastLoggedFB = -1;
    static int logCount = 0;
    if (logCount < 3 && curFB != lastLoggedFB) {
        lastLoggedFB = curFB;
        logCount++;
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] presentRenderbuffer#%d ok=%d main=%d curRB=%d curFB=%d attType=0x%x attRB=%d",
                  logCount, ok ? 1 : 0, [NSThread isMainThread] ? 1 : 0, curRB, curFB, attType, attRB]);
    }
    return ok;
}
@end

static void zrpg_remove_mkxpz_exit_overlay(void) {
    gMKXPZWindowAttached = NO;
    if (gMKXPZExitOverlayWindow) {
        gMKXPZExitOverlayWindow.hidden = YES;
        gMKXPZExitOverlayWindow = nil;
    }
}

static SDL_Scancode zrpg_scancode_for_code(const char *code) {
    if (!code) return SDL_SCANCODE_UNKNOWN;
    if (strcmp(code, "ArrowUp") == 0)    return SDL_SCANCODE_UP;
    if (strcmp(code, "ArrowDown") == 0)  return SDL_SCANCODE_DOWN;
    if (strcmp(code, "ArrowLeft") == 0)  return SDL_SCANCODE_LEFT;
    if (strcmp(code, "ArrowRight") == 0) return SDL_SCANCODE_RIGHT;
    if (strcmp(code, "Enter") == 0)      return SDL_SCANCODE_RETURN;
    if (strcmp(code, "Escape") == 0)     return SDL_SCANCODE_ESCAPE;
    if (strcmp(code, "Space") == 0)      return SDL_SCANCODE_SPACE;
    if (strcmp(code, "Tab") == 0)        return SDL_SCANCODE_TAB;
    if (strcmp(code, "Backspace") == 0)  return SDL_SCANCODE_BACKSPACE;
    if (strcmp(code, "ShiftLeft") == 0)  return SDL_SCANCODE_LSHIFT;
    if (strcmp(code, "ShiftRight") == 0) return SDL_SCANCODE_RSHIFT;
    if (strcmp(code, "ControlLeft") == 0)  return SDL_SCANCODE_LCTRL;
    if (strcmp(code, "ControlRight") == 0) return SDL_SCANCODE_RCTRL;
    if (strcmp(code, "AltLeft") == 0)    return SDL_SCANCODE_LALT;
    if (strcmp(code, "AltRight") == 0)   return SDL_SCANCODE_RALT;
    if (strcmp(code, "PageUp") == 0)     return SDL_SCANCODE_PAGEUP;
    if (strcmp(code, "PageDown") == 0)   return SDL_SCANCODE_PAGEDOWN;
    if (strcmp(code, "F5") == 0)  return SDL_SCANCODE_F5;
    if (strcmp(code, "F9") == 0)  return SDL_SCANCODE_F9;
    if (strcmp(code, "F12") == 0) return SDL_SCANCODE_F12;
    if (strncmp(code, "Key", 3) == 0 && code[3] >= 'A' && code[3] <= 'Z' && code[4] == '\0') {
        return (SDL_Scancode)(SDL_SCANCODE_A + (code[3] - 'A'));
    }
    if (strncmp(code, "Digit", 5) == 0 && code[5] >= '0' && code[5] <= '9' && code[6] == '\0') {
        return code[5] == '0' ? SDL_SCANCODE_0 : (SDL_Scancode)(SDL_SCANCODE_1 + (code[5] - '1'));
    }
    return SDL_SCANCODE_UNKNOWN;
}
#endif

static volatile BOOL gMKXPZStopRequested = NO;

int zrpg_mkxpz_run_game(const char *gameFolderPath, const char *saveFolderPath) {
    if (!gameFolderPath || strlen(gameFolderPath) == 0) {
        NSLog(@"[ZRpg Play / mkxp-z] Invalid game folder path");
        return -1;
    }

    gMKXPZStopRequested = NO;
    mkxp_log([NSString stringWithFormat:@"[mkxp-z] Launching: %s (saves: %s)",
              gameFolderPath, saveFolderPath ? saveFolderPath : "(default)"]);

#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *gamePath = [NSString stringWithUTF8String:gameFolderPath];
    if (![fm changeCurrentDirectoryPath:gamePath]) {
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] Failed to chdir to %@", gamePath]);
        return -2;
    }
    NSString *cfg = [NSString stringWithContentsOfFile:[gamePath stringByAppendingPathComponent:@"mkxp.json"] encoding:NSUTF8StringEncoding error:nil];
    if (cfg) {
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] mkxp.json: %@", [cfg stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]);
    }
    NSArray<NSString *> *topFiles = [fm contentsOfDirectoryAtPath:gamePath error:nil];
    mkxp_log([NSString stringWithFormat:@"[mkxp-z] root files: %@", [topFiles componentsJoinedByString:@", "]]);
    NSArray<NSString *> *dataFiles = [fm contentsOfDirectoryAtPath:[gamePath stringByAppendingPathComponent:@"Data"] error:nil];
    if (dataFiles) {
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] Data files: %@", [dataFiles componentsJoinedByString:@", "]]);
    }
    NSArray<NSString *> *docsPaths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    if (docsPaths.count > 0) {
        NSString *vxAceRTP = [docsPaths.firstObject stringByAppendingPathComponent:@"RTP/RPGVXAce"];
        NSArray<NSString *> *rtpTop = [fm contentsOfDirectoryAtPath:vxAceRTP error:nil];
        BOOL hasWorldA1 = [fm fileExistsAtPath:[vxAceRTP stringByAppendingPathComponent:@"Graphics/Tilesets/World_A1.png"]];
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] RTP/RPGVXAce (%@): [%@] hasWorld_A1=%d",
                  vxAceRTP, rtpTop ? [rtpTop componentsJoinedByString:@", "] : @"(missing)", hasWorldA1 ? 1 : 0]);
    }

    setenv("SDL_OPENGL_ES_DRIVER", "1", 1);
    SDL_SetHint(SDL_HINT_OPENGL_ES_DRIVER, "1");
    SDL_SetMainReady();
    zrpg_install_sdl_window_hook();
    gMKXPZWindowAttached = NO;

    // Redirect stdout & stderr so mkxp-z Debug(), GL/AL errors, and Ruby output appear in Engine Debug Log
    int savedStdout = dup(STDOUT_FILENO);
    int savedStderr = dup(STDERR_FILENO);
    int logPipe[2] = {-1, -1};
    if (pipe(logPipe) == 0) {
        dup2(logPipe[1], STDOUT_FILENO);
        dup2(logPipe[1], STDERR_FILENO);
        close(logPipe[1]);
        setvbuf(stdout, NULL, _IONBF, 0);
        setvbuf(stderr, NULL, _IONBF, 0);
        int readFd = logPipe[0];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            char buf[1024];
            NSMutableString *acc = [NSMutableString string];
            NSInteger metalBgCount = 0;
            ssize_t n;
            while ((n = read(readFd, buf, sizeof(buf) - 1)) > 0) {
                buf[n] = '\0';
                NSString *chunk = [NSString stringWithUTF8String:buf];
                if (!chunk) chunk = [NSString stringWithCString:buf encoding:NSISOLatin1StringEncoding];
                if (chunk) {
                    [acc appendString:chunk];
                    NSRange nl;
                    while ((nl = [acc rangeOfString:@"\n"]).location != NSNotFound) {
                        NSString *line = [acc substringToIndex:nl.location];
                        [acc deleteCharactersInRange:NSMakeRange(0, nl.location + 1)];
                        if (line.length > 0) {
                            if ([line containsString:@"GLDRendererMetal command buffer completion error"]) {
                                metalBgCount++;
                                if (metalBgCount > 3) continue;
                            }
                            zrpg_engine_log([[NSString stringWithFormat:@"[mkxp-z/out] %@", line] UTF8String]);
                        }
                    }
                }
            }
            if (acc.length > 0) {
                zrpg_engine_log([[NSString stringWithFormat:@"[mkxp-z/out] %@", acc] UTF8String]);
            }
            close(readFd);
        });
    }

    char *argv[] = { (char *)"mkxp-z", nullptr };
    int rc = -1;
    @try {
        try {
            mkxp_log(@"[mkxp-z] Calling mkxpz_main...");
            rc = mkxpz_main(1, argv);
        } catch (const std::exception &e) {
            mkxp_log([NSString stringWithFormat:@"[mkxp-z] C++ exception: %s", e.what()]);
            rc = -4;
        } catch (...) {
            mkxp_log(@"[mkxp-z] Unknown C++ exception");
            rc = -5;
        }
    } @catch (NSException *ex) {
        mkxp_log([NSString stringWithFormat:@"[mkxp-z] ObjC exception: %@ (%@)", ex.name, ex.reason]);
        rc = -6;
    }
    if (savedStdout >= 0) { dup2(savedStdout, STDOUT_FILENO); close(savedStdout); }
    if (savedStderr >= 0) { dup2(savedStderr, STDERR_FILENO); close(savedStderr); }
    zrpg_remove_mkxpz_exit_overlay();
    const char *sdlErr = SDL_GetError();
    mkxp_log([NSString stringWithFormat:@"[mkxp-z] Exited code=%d sdlErr=%s", rc, (sdlErr && sdlErr[0]) ? sdlErr : "(none)"]);
    return rc;
#else
    NSLog(@"[ZRpg Play / mkxp-z] Not linked in this build target (e.g. iOS Simulator).");
    return -3;
#endif
}

void zrpg_mkxpz_stop(void) {
    gMKXPZStopRequested = YES;
#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
    SDL_Event quitEv;
    memset(&quitEv, 0, sizeof(quitEv));
    quitEv.type = SDL_QUIT;
    SDL_PushEvent(&quitEv);
#endif
    NSLog(@"[ZRpg Play / mkxp-z] Stop requested");
}

void zrpg_mkxpz_send_key(int down, const char *code) {
#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
    SDL_Scancode sc = zrpg_scancode_for_code(code);
    if (sc == SDL_SCANCODE_UNKNOWN) return;

    SDL_Event ev;
    memset(&ev, 0, sizeof(ev));
    ev.type = down ? SDL_KEYDOWN : SDL_KEYUP;
    ev.key.state = down ? SDL_PRESSED : SDL_RELEASED;
    ev.key.repeat = 0;
    ev.key.keysym.scancode = sc;
    ev.key.keysym.sym = SDL_GetKeyFromScancode(sc);
    ev.key.keysym.mod = KMOD_NONE;
    SDL_PushEvent(&ev);
#else
    (void)down;
    (void)code;
#endif
}

void zrpg_mkxpz_send_touch(int phase, float x, float y) {
#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
    SDL_Event ev;
    memset(&ev, 0, sizeof(ev));
    if (phase == 0) ev.type = SDL_FINGERDOWN;
    else if (phase == 1) ev.type = SDL_FINGERMOTION;
    else ev.type = SDL_FINGERUP;
    ev.tfinger.touchId = 0;
    ev.tfinger.fingerId = 0;
    ev.tfinger.x = x;
    ev.tfinger.y = y;
    ev.tfinger.pressure = (phase == 2) ? 0.0f : 1.0f;
    SDL_PushEvent(&ev);
#else
    (void)phase; (void)x; (void)y;
#endif
}
