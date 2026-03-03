package de.tags.plugin.gui;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.model.TeamTag;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.Bukkit;
import org.bukkit.Material;
import org.bukkit.entity.Player;
import org.bukkit.inventory.Inventory;
import java.util.*;
public class TeamTagGUI {
    private final TagsPlugin plugin;
    public TeamTagGUI(TagsPlugin plugin) { this.plugin = plugin; }
    public void open(Player player) {
        String title = ColorUtil.colorize(plugin.getConfig().getString("gui.team-title", "&6Team-Tag"));
        Inventory inv = Bukkit.createInventory(null, 27, title);
        GUIHelper.fillBorder(inv, 27);
        boolean hasTag = plugin.getTeamTagManager().hasTeamTag(player.getUniqueId());
        if (hasTag) {
            TeamTag tt = plugin.getTeamTagManager().getTeamTag(player.getUniqueId());
            inv.setItem(13, GUIHelper.buildItem(Material.NAME_TAG, "&6Dein Team-Tag",
                List.of("&7" + tt.getFormatted(), "", "&7Farbe: " + tt.getColorCode().replace("&","\u00a7") + "\u25a0", "&7Name: &f" + tt.getName())));
            inv.setItem(10, GUIHelper.buildItem(Material.CYAN_DYE, "&bFarbe aendern", List.of("&7Waehle eine neue Farbe", "&eKlicken")));
            inv.setItem(16, GUIHelper.buildItem(Material.BARRIER, "&cTag loeschen",   List.of("&7Loescht deinen Team-Tag", "&eKlicken")));
            String currentId = plugin.getTagManager().getTagId(player);
            boolean isActive = currentId != null && currentId.equals("team_" + player.getUniqueId());
            inv.setItem(22, GUIHelper.buildItem(isActive ? Material.LIME_DYE : Material.GRAY_DYE,
                isActive ? "&aAktiv \u2714" : "&eAls Tag aktivieren",
                List.of(isActive ? "&7Dein Team-Tag ist aktiv" : "&eKlicken zum Aktivieren")));
        } else {
            inv.setItem(13, GUIHelper.buildItem(Material.WRITABLE_BOOK, "&aTeam-Tag erstellen",
                List.of("&7Erstelle deinen eigenen Tag!", "&71. Name im Chat eingeben", "&72. Farbe auswaehlen", "", "&eKlicken")));
        }
        inv.setItem(18, GUIHelper.buildItem(Material.ARROW, "&7<< Zurueck", List.of()));
        player.openInventory(inv);
    }
    public void openColorPicker(Player player) {
        String title = ColorUtil.colorize(plugin.getConfig().getString("gui.color-title", "&bFarbe"));
        Inventory inv = Bukkit.createInventory(null, 27, title);
        GUIHelper.fillBorder(inv, 27);
        int[] slots = {10,11,12,13,14,15,16,19,20,21,22,23,24,25};
        int i = 0;
        for (Map.Entry<String, de.tags.plugin.util.ColorUtil.ColorEntry> entry : de.tags.plugin.util.ColorUtil.COLORS.entrySet()) {
            if (i >= slots.length) break;
            inv.setItem(slots[i++], GUIHelper.buildItem(entry.getValue().material(), entry.getValue().displayName(),
                List.of("&7Code: &f" + entry.getKey(), "", "&eKlicken")));
        }
        inv.setItem(18, GUIHelper.buildItem(Material.ARROW, "&7<< Zurueck", List.of()));
        player.openInventory(inv);
    }
}
