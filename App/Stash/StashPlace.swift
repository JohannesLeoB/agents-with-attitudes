import Shell
import Stash

struct StashPlace: Identifiable {
    let id: String
    let icon: Icon
    let title: String
    let target: Workspace
    var count = 0
    var drop: DropTarget?
    var named = false
}
