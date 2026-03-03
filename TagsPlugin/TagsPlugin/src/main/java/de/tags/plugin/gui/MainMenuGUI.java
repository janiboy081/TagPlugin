package de.tags.plugin.gui;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.manager.*;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.Bukkit;
import org.bukkit.Material;
import org.bukkit.entity.Player;
import org.bukkit.inventory.Inventory;
import java.util.List;
public class MainMenuGUI {
    private final TagsPlugin plugin;
    public MainMenuGUI(TagsPlugin plugin) { this.plugin = plugin; }
    public void open(Player player) {
        String title = ColorUtil.colorize(plugin.getConfig().getString("gui.main-title", "&6Tags"));
        Inventory inv = Bukkit.createInventory(null, 27, title);
        TagManager tm   = plugin.getTagManager();
        TeamTagManager ttm = plugin.getTeamTagManager();
        GUIHelper.fillBorder(inv, 27);
        inv.setItem(11, GUIHelper.buildItem(Material.NAME_TAG, "&6>> Tag auswaehlen <<",
            List.of("&7Waehle aus vordefinierten Tags", "&7die fuer dich freigeschaltet sind.", "", "&eKlicken")));
        String teamLine = ttm.hasTeamTag(player.getUniqueId())
            ? "&7Aktiv: " + ttm.getTeamTag(player.getUniqueId()).getFormatted()
            : "&7Noch kein Team-Tag";
        inv.setItem(13, GUIHelper.buildItem(Material.PLAYER_HEAD, "&d>> Eigener Team-Tag <<",
            List.of(teamLine, "", "&eKlicken")));
        if (player.hasPermission("tags.admin"))
            inv.setItem(15, GUIHelper.buildItem(Material.COMMAND_BLOCK, "&c>> Admin-Panel <<",
                List.of("&7Alle Tags verwalten", "", "&eKlicken")));
        String activeTag = tm.getActiveTagFormatted(player, ttm);
        inv.setItem(4, GUIHelper.buildItem(Material.CLOCK, "&7>> Dein aktiver Tag <<",
            List.of(activeTag != null ? "&7" + activeTag : "&cKein Tag aktiv")));
        player.openInventory(inv);
    }
}
