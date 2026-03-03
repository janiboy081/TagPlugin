package de.tags.plugin.manager;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.model.TeamTag;
import org.bukkit.configuration.file.*;
import java.io.*;
import java.util.*;
public class TeamTagManager {
    private final TagsPlugin plugin;
    private final Map<UUID, TeamTag> teamTags = new HashMap<>();
    private File dataFile;
    private FileConfiguration dataConfig;

    public TeamTagManager(TagsPlugin plugin) { this.plugin = plugin; loadData(); }

    private void loadData() {
        dataFile = new File(plugin.getDataFolder(), "teamtags.yml");
        if (!dataFile.exists()) { plugin.getDataFolder().mkdirs(); try { dataFile.createNewFile(); } catch (IOException e) {} }
        dataConfig = YamlConfiguration.loadConfiguration(dataFile);
        var sec = dataConfig.getConfigurationSection("tags");
        if (sec == null) return;
        sec.getKeys(false).forEach(k -> {
            try {
                UUID uuid = UUID.fromString(k);
                String name  = sec.getString(k + ".name", "?");
                String color = sec.getString(k + ".color", "&f");
                teamTags.put(uuid, new TeamTag(uuid, name, color));
            } catch (IllegalArgumentException ignored) {}
        });
    }

    public void save() {
        teamTags.forEach((uuid, tt) -> {
            dataConfig.set("tags." + uuid + ".name",  tt.getName());
            dataConfig.set("tags." + uuid + ".color", tt.getColorCode());
        });
        try { dataConfig.save(dataFile); } catch (IOException ignored) {}
    }

    public void createTeamTag(UUID uuid, String name, String color) {
        TeamTag tt = new TeamTag(uuid, name, color);
        teamTags.put(uuid, tt);
        dataConfig.set("tags." + uuid + ".name",  name);
        dataConfig.set("tags." + uuid + ".color", color);
        try { dataConfig.save(dataFile); } catch (IOException ignored) {}
    }

    public void deleteTeamTag(UUID uuid) {
        teamTags.remove(uuid);
        dataConfig.set("tags." + uuid, null);
        try { dataConfig.save(dataFile); } catch (IOException ignored) {}
    }

    public boolean hasTeamTag(UUID uuid)  { return teamTags.containsKey(uuid); }
    public TeamTag getTeamTag(UUID uuid)  { return teamTags.get(uuid); }
    public Map<UUID, TeamTag> getAll()    { return Collections.unmodifiableMap(teamTags); }
}
