#include <grp.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(int argc, char **argv) {
  if (argc < 2) {
    fprintf(stderr, "usage: %s <command> [args...]\n", argv[0]);
    return 2;
  }
  if (geteuid() != 0) {
    fprintf(stderr, "claude-run-erhai: must be run as root\n");
    return 1;
  }

  struct group *proxy_group = getgrnam("claude_proxy");
  if (proxy_group == NULL) {
    fprintf(stderr, "claude-run-erhai: group claude_proxy not found\n");
    return 1;
  }
  struct passwd *user = getpwnam("erhai");
  if (user == NULL) {
    fprintf(stderr, "claude-run-erhai: user erhai not found\n");
    return 1;
  }

  if (initgroups(user->pw_name, proxy_group->gr_gid) != 0) {
    perror("initgroups");
    return 1;
  }
  if (setgid(proxy_group->gr_gid) != 0) {
    perror("setgid");
    return 1;
  }
  if (setuid(user->pw_uid) != 0) {
    perror("setuid");
    return 1;
  }
  if (setenv("HOME", user->pw_dir, 1) != 0 ||
      setenv("USER", user->pw_name, 1) != 0 ||
      setenv("LOGNAME", user->pw_name, 1) != 0) {
    perror("setenv");
    return 1;
  }

  execvp(argv[1], &argv[1]);
  perror("execvp");
  return 127;
}
